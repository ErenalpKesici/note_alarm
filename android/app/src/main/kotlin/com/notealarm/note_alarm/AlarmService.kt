package com.notealarm.note_alarm

import android.app.Notification
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.util.Log

/** Plays the alarm, keeps the ringing notification up and opens the ring screen. */
class AlarmService : Service() {
    companion object {
        const val ACTION_RING = "com.notealarm.note_alarm.RING"
        const val ACTION_SNOOZE = "com.notealarm.note_alarm.SNOOZE"
        const val ACTION_DISMISS = "com.notealarm.note_alarm.DISMISS"

        /** For a medicine: records the dose as taken (or skipped) and stops ringing. */
        const val ACTION_TAKEN = "com.notealarm.note_alarm.TAKEN"
        const val ACTION_SKIP = "com.notealarm.note_alarm.SKIP"

        /** Optional with ACTION_SNOOZE; without it the default snooze length is used. */
        const val EXTRA_SNOOZE_MINUTES = "snooze_minutes"

        /** After this long the sound stops and the alarm is posted as missed. */
        private const val RING_TIMEOUT_MS = 10 * 60 * 1000L

        /** Id of the alarm that is ringing right now, or -1. */
        @Volatile
        var ringingId = -1
            private set
    }

    private val handler = Handler(Looper.getMainLooper())
    private val timeout = Runnable { onTimeout() }
    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var currentNotification: Notification? = null
    private var rangAt = 0L

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val id = intent?.getIntExtra(EXTRA_ALARM_ID, -1) ?: -1
        when (intent?.action) {
            ACTION_RING -> ring(id)
            ACTION_SNOOZE -> snooze(id, intent.getIntExtra(EXTRA_SNOOZE_MINUTES, 0))
            ACTION_DISMISS -> dismiss(id)
            ACTION_TAKEN -> recordDose(id, skipped = false)
            ACTION_SKIP -> recordDose(id, skipped = true)
            else -> stopIfIdle()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(timeout)
        stopSound()
        stopVibration()
        releaseWakeLock()
        ringingId = -1
        super.onDestroy()
    }

    private fun ring(id: Int) {
        val alarm = AlarmStore.get(this, id)?.takeIf { it.enabled }
        if (alarm == null) {
            // startForegroundService() obliges us to go foreground even when there is nothing to ring.
            goForeground(currentNotification ?: AlarmNotifications.placeholder(this))
            stopIfIdle()
            return
        }

        // The dose this ring is for: a snoozed medicine keeps the one it first rang for.
        val dueAt = when {
            !alarm.isMedicine -> null
            alarm.snoozedUntil != null && alarm.dueAt != null -> alarm.dueAt
            else -> alarm.scheduledFor ?: System.currentTimeMillis()
        }

        // Already taken (or skipped) from the app ahead of time: nothing to remind.
        val alreadyDone = alarm.isMedicine && DoseLog.has(this, id, dueAt)

        // Clear the snooze and queue the next occurrence of a repeating alarm right away.
        val updated = alarm.copy(snoozedUntil = null, dueAt = if (alreadyDone) null else dueAt)
        AlarmStore.put(this, updated)
        AlarmScheduler.schedule(this, updated)

        if (alreadyDone) {
            goForeground(currentNotification ?: AlarmNotifications.placeholder(this))
            stopIfIdle()
            return
        }

        // A new alarm replaces one that is still ringing; keep the old text as a missed notification.
        if (ringingId != -1 && ringingId != id) {
            AlarmStore.get(this, ringingId)?.let {
                finishAlarm(it, dismissed = false)
                AlarmNotifications.postMissed(this, it, rangAt)
            }
        }

        rangAt = System.currentTimeMillis()
        ringingId = id
        AlarmNotifications.cancelMissed(this, id)

        val notification = AlarmNotifications.ringing(this, updated, rangAt)
        currentNotification = notification
        goForeground(notification)
        acquireWakeLock()
        startSound()
        startVibration()
        handler.removeCallbacks(timeout)
        handler.postDelayed(timeout, RING_TIMEOUT_MS)
        bringToFront(id)
    }

    private fun snooze(id: Int, requestedMinutes: Int) {
        val minutes = if (requestedMinutes > 0) requestedMinutes else AppSettings.snoozeMinutes(this)
        AlarmStore.get(this, id)?.let {
            val snoozed = it.copy(
                enabled = true,
                snoozedUntil = System.currentTimeMillis() + minutes * 60_000L,
            )
            AlarmStore.put(this, snoozed)
            AlarmScheduler.schedule(this, snoozed)
        }
        AlarmNotifications.cancelMissed(this, id)
        stopRinging(id, closeScreen = true)
    }

    private fun dismiss(id: Int) {
        AlarmStore.get(this, id)?.let { finishAlarm(it, dismissed = true) }
        AlarmNotifications.cancelMissed(this, id)
        stopRinging(id, closeScreen = true)
    }

    /** "I took it" / "Skip this dose", from the ring screen, the notification or the missed notification. */
    private fun recordDose(id: Int, skipped: Boolean) {
        AlarmStore.get(this, id)?.takeIf { it.isMedicine }?.let {
            DoseLog.record(this, it, it.dueAt, skipped)
            // A pending snooze was only there to remind about this dose.
            val done = it.copy(dueAt = null, snoozedUntil = null)
            AlarmStore.put(this, done)
            AlarmScheduler.schedule(this, done)
            AlarmStore.get(this, id)?.let { stored -> finishAlarm(stored, dismissed = true) }
        }
        AlarmNotifications.cancelMissed(this, id)
        stopRinging(id, closeScreen = true)
    }

    private fun onTimeout() {
        val id = ringingId
        if (id == -1) return
        AlarmStore.get(this, id)?.let {
            finishAlarm(it, dismissed = false)
            AlarmNotifications.postMissed(this, it, rangAt)
        }
        // Leave the ring screen up so the text is still there when the phone is picked up.
        stopRinging(id, closeScreen = false)
    }

    /** A one-time alarm turns itself off once it has rung; a dismissed test alarm is removed. */
    private fun finishAlarm(alarm: Alarm, dismissed: Boolean) {
        if (alarm.test && dismissed) {
            AlarmScheduler.cancel(this, alarm.id)
            AlarmStore.delete(this, alarm.id)
        } else if (!alarm.repeating && alarm.nextTrigger() == null) {
            AlarmStore.put(this, alarm.copy(enabled = false))
        }
    }

    private fun stopRinging(id: Int, closeScreen: Boolean) {
        if (id != ringingId) {
            stopIfIdle()
            return
        }
        handler.removeCallbacks(timeout)
        stopSound()
        stopVibration()
        releaseWakeLock()
        ringingId = -1
        currentNotification = null
        AlarmActivity.ringingStopped(id, closeScreen)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun stopIfIdle() {
        if (ringingId != -1) return
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun goForeground(notification: Notification) {
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                try {
                    // Allowed for apps that hold the exact alarm permission and keep an alarm going.
                    startForeground(AlarmNotifications.ID_RING, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SYSTEM_EXEMPTED)
                } catch (e: Exception) {
                    Log.w(TAG, "systemExempted refused, using mediaPlayback", e)
                    startForeground(AlarmNotifications.ID_RING, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
                }
            } else {
                startForeground(AlarmNotifications.ID_RING, notification)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Could not go foreground", e)
            getSystemService(NotificationManager::class.java).notify(AlarmNotifications.ID_RING, notification)
        }
    }

    /**
     * The full-screen intent only takes over the screen when the phone is locked or the screen is off.
     * Starting the activity directly also covers "phone in use"; Android allows it once the user has
     * granted "Display over other apps" (plus Xiaomi's "pop-up windows while running in background").
     */
    private fun bringToFront(id: Int) {
        try {
            startActivity(AlarmActivity.intent(this, id))
        } catch (e: Exception) {
            Log.w(TAG, "Direct launch of the ring screen was blocked", e)
        }
    }

    private fun startSound() {
        stopSound()
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val candidates = listOfNotNull(
            runCatching { RingtoneManager.getActualDefaultRingtoneUri(this, RingtoneManager.TYPE_ALARM) }.getOrNull(),
            Settings.System.DEFAULT_ALARM_ALERT_URI,
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE),
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
        )
        for (uri: Uri in candidates) {
            val p = MediaPlayer()
            try {
                p.setAudioAttributes(attributes)
                p.setDataSource(this, uri)
                p.isLooping = true
                p.prepare()
                p.start()
                player = p
                return
            } catch (e: Exception) {
                Log.w(TAG, "Cannot play $uri", e)
                p.release()
            }
        }
    }

    private fun stopSound() {
        player?.let {
            runCatching { it.stop() }
            it.release()
        }
        player = null
    }

    private fun startVibration() {
        val v = if (Build.VERSION.SDK_INT >= 31) {
            getSystemService(VibratorManager::class.java).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Vibrator::class.java)
        }
        if (v == null || !v.hasVibrator()) return
        vibrator = v
        val effect = VibrationEffect.createWaveform(longArrayOf(0, 800, 800), 0)
        if (Build.VERSION.SDK_INT >= 33) {
            v.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM))
        } else {
            @Suppress("DEPRECATION")
            v.vibrate(effect, AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build())
        }
    }

    private fun stopVibration() {
        vibrator?.cancel()
        vibrator = null
    }

    private fun acquireWakeLock() {
        if (wakeLock?.isHeld == true) return
        wakeLock = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "NoteAlarm:ring")
            .apply { acquire(RING_TIMEOUT_MS + 60_000L) }
    }

    private fun releaseWakeLock() {
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
    }
}
