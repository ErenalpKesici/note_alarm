package com.notealarm.note_alarm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import java.util.Date

object AlarmNotifications {
    const val CHANNEL_RING = "ring"
    const val CHANNEL_MISSED = "missed"
    const val ID_RING = 1
    private const val ID_MISSED_BASE = 1000

    /** Android trims longer notification text anyway; the ring screen shows all of it. */
    private const val MAX_NOTIFICATION_TEXT = 4000

    fun ensureChannels(c: Context) {
        // Re-creating a channel only updates its name and description, so this also follows language changes.
        val ring = NotificationChannel(CHANNEL_RING, c.getString(R.string.channel_ring), NotificationManager.IMPORTANCE_HIGH).apply {
            description = c.getString(R.string.channel_ring_description)
            setSound(null, null) // The service plays the alarm sound itself.
            enableVibration(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setBypassDnd(true)
        }
        val missed = NotificationChannel(CHANNEL_MISSED, c.getString(R.string.channel_missed), NotificationManager.IMPORTANCE_HIGH).apply {
            description = c.getString(R.string.channel_missed_description)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        c.getSystemService(NotificationManager::class.java).createNotificationChannels(listOf(ring, missed))
    }

    fun displayText(c: Context, alarm: Alarm): String {
        if (!alarm.isMedicine) return alarm.text.trimEnd().ifBlank { c.getString(R.string.default_text) }
        return listOf(medicineLine(alarm), alarm.text.trim()).filter { it.isNotEmpty() }.joinToString("\n\n")
    }

    /** "Aspirin · 1 pill". */
    fun medicineLine(alarm: Alarm) =
        listOf(alarm.medicine.trim(), alarm.dose.trim()).filter { it.isNotEmpty() }.joinToString(" · ")

    fun ringing(c: Context, alarm: Alarm, rangAt: Long): Notification {
        ensureChannels(c)
        val open = PendingIntent.getActivity(c, alarm.id, AlarmActivity.intent(c, alarm.id), PENDING_FLAGS)
        val text = displayText(c, alarm)
        return Notification.Builder(c, CHANNEL_RING)
            .setSmallIcon(R.drawable.ic_stat_alarm)
            .setContentTitle(
                c.getString(if (alarm.isMedicine) R.string.medicine_title else R.string.alarm_title, formatTime(c, rangAt))
            )
            .setContentText(firstLine(text))
            .setStyle(Notification.BigTextStyle().bigText(clip(text)))
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setContentIntent(open)
            .setFullScreenIntent(open, true)
            .addAction(
                serviceAction(
                    c, alarm.id, AlarmService.ACTION_SNOOZE,
                    c.getString(R.string.snooze, AppSettings.durationLabel(c, AppSettings.snoozeMinutes(c))),
                )
            )
            .addAction(
                if (alarm.isMedicine) {
                    serviceAction(c, alarm.id, AlarmService.ACTION_TAKEN, c.getString(R.string.took_it))
                } else {
                    serviceAction(c, alarm.id, AlarmService.ACTION_DISMISS, c.getString(R.string.dismiss))
                }
            )
            .build()
    }

    /** Last resort when the ringing service can't start: the full-screen intent still opens the ring screen. */
    fun notifyRinging(c: Context, alarm: Alarm) {
        c.getSystemService(NotificationManager::class.java)
            .notify(ID_RING, ringing(c, alarm, System.currentTimeMillis()))
    }

    fun postMissed(c: Context, alarm: Alarm, rangAt: Long) {
        ensureChannels(c)
        val open = PendingIntent.getActivity(c, alarm.id, AlarmActivity.intent(c, alarm.id), PENDING_FLAGS)
        val text = displayText(c, alarm)
        val notification = Notification.Builder(c, CHANNEL_MISSED)
            .setSmallIcon(R.drawable.ic_stat_alarm)
            .setContentTitle(
                c.getString(if (alarm.isMedicine) R.string.missed_medicine_title else R.string.missed_title, formatTime(c, rangAt))
            )
            .setContentText(firstLine(text))
            .setStyle(Notification.BigTextStyle().bigText(clip(text)))
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        c.getSystemService(NotificationManager::class.java).notify(ID_MISSED_BASE + alarm.id, notification)
    }

    fun cancelMissed(c: Context, id: Int) =
        c.getSystemService(NotificationManager::class.java).cancel(ID_MISSED_BASE + id)

    /** Only used to satisfy startForegroundService() when there is nothing to ring. */
    fun placeholder(c: Context): Notification {
        ensureChannels(c)
        return Notification.Builder(c, CHANNEL_MISSED)
            .setSmallIcon(R.drawable.ic_stat_alarm)
            .setContentTitle(c.getString(R.string.app_name))
            .build()
    }

    private fun serviceAction(c: Context, id: Int, action: String, title: String): Notification.Action {
        val intent = Intent(c, AlarmService::class.java).setAction(action).putExtra(EXTRA_ALARM_ID, id)
        val pending = PendingIntent.getService(c, id, intent, PENDING_FLAGS)
        return Notification.Action.Builder(null as Icon?, title, pending).build()
    }

    private fun formatTime(c: Context, millis: Long): String =
        android.text.format.DateFormat.getTimeFormat(c).format(Date(millis))

    private fun firstLine(text: String) = text.lineSequence().firstOrNull { it.isNotBlank() }?.trim() ?: text

    private fun clip(text: String) =
        if (text.length > MAX_NOTIFICATION_TEXT) text.take(MAX_NOTIFICATION_TEXT) + "…" else text
}
