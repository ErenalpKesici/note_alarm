package com.notealarm.note_alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

const val EXTRA_ALARM_ID = "alarm_id"
const val PENDING_FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
const val TAG = "NoteAlarm"

object AlarmScheduler {
    private const val ACTION_FIRE = "com.notealarm.note_alarm.FIRE"

    /**
     * Uses setAlarmClock: the most reliable kind of alarm on Android. It fires exactly on time even in
     * Doze, and it allows the alarm service to start in the foreground from the background.
     */
    fun schedule(c: Context, alarm: Alarm) = setSystemAlarm(c, alarm.id, alarm.nextTrigger())

    fun cancel(c: Context, id: Int) = c.getSystemService(AlarmManager::class.java).cancel(fireIntent(c, id))

    /** Alarms missed by up to this much (phone off, app force-stopped) still ring; older ones are shown as missed. */
    private const val LATE_RING_WINDOW_MS = 30 * 60 * 1000L

    /**
     * Puts every alarm back in AlarmManager. Called after a restart, an app update, a clock change and
     * whenever the app is opened, which also catches alarms that should have rung while it couldn't.
     */
    fun rescheduleAll(c: Context) {
        val now = System.currentTimeMillis()
        for (alarm in AlarmStore.all(c)) {
            val missedAt = alarm.scheduledFor?.takeIf { alarm.enabled && it <= now }
            // For a medicine: the dose that was missed (a missed snooze still belongs to its first ring).
            val dueAt = when {
                !alarm.isMedicine || missedAt == null -> alarm.dueAt
                alarm.snoozedUntil != null && alarm.dueAt != null -> alarm.dueAt
                else -> missedAt
            }
            when {
                missedAt == null -> schedule(c, alarm)
                now - missedAt <= LATE_RING_WINDOW_MS -> {
                    // Ring right away. Stored as a short snooze, so a second reschedule keeps it.
                    val late = alarm.copy(snoozedUntil = now + 2_000L, dueAt = dueAt)
                    AlarmStore.put(c, late)
                    schedule(c, late)
                }
                else -> {
                    // A dose already taken from the app needs no "missed" notice.
                    val done = alarm.isMedicine && DoseLog.has(c, alarm.id, dueAt)
                    if (!done) AlarmNotifications.postMissed(c, alarm, missedAt)
                    var after = alarm.copy(snoozedUntil = null, dueAt = if (done) null else dueAt)
                    if (!after.repeating && after.nextTrigger() == null) after = after.copy(enabled = false)
                    AlarmStore.put(c, after)
                    schedule(c, after)
                }
            }
        }
    }

    private fun setSystemAlarm(c: Context, id: Int, at: Long?) {
        val am = c.getSystemService(AlarmManager::class.java)
        val fire = fireIntent(c, id)
        if (at == null) {
            am.cancel(fire)
        } else {
            val show = PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java), PENDING_FLAGS)
            try {
                am.setAlarmClock(AlarmManager.AlarmClockInfo(at, show), fire)
            } catch (e: SecurityException) {
                Log.w(TAG, "Exact alarms not allowed, falling back to an inexact alarm", e)
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, fire)
            }
        }
        AlarmStore.setScheduledFor(c, id, at)
    }

    private fun fireIntent(c: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(
        c, id,
        Intent(c, AlarmReceiver::class.java).setAction(ACTION_FIRE).putExtra(EXTRA_ALARM_ID, id),
        PENDING_FLAGS,
    )
}

/** Fired by AlarmManager when it's time: hands over to the ringing service. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(EXTRA_ALARM_ID, -1)
        val service = Intent(context, AlarmService::class.java)
            .setAction(AlarmService.ACTION_RING)
            .putExtra(EXTRA_ALARM_ID, id)
        try {
            context.startForegroundService(service)
        } catch (e: Exception) {
            // The system refused to start the service: at least show the alarm.
            Log.e(TAG, "Could not start the alarm service", e)
            AlarmStore.get(context, id)?.let { AlarmNotifications.notifyRinging(context, it) }
        }
    }
}

/** Alarms are wiped on reboot, app update and clock changes, so put them back. */
class RescheduleReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED || intent.action == "android.intent.action.QUICKBOOT_POWERON") {
            BootCheck.markStartedAfterBoot(context)
        }
        AlarmScheduler.rescheduleAll(context)
    }
}

/**
 * Tells whether the phone let the app start by itself after the last restart. realme/OPPO
 * ("auto launch") and Xiaomi ("Autostart") silently block that unless the user allows it.
 */
object BootCheck {
    private const val PREFS = "note_alarm_boot"
    private const val KEY_STARTED_ON_BOOT = "started_on_boot"
    private const val KEY_FIRST_BOOT = "first_boot"
    private const val BROADCAST_GRACE_MS = 5 * 60 * 1000L

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun bootCount(c: Context) =
        android.provider.Settings.Global.getInt(c.contentResolver, android.provider.Settings.Global.BOOT_COUNT, -1)

    fun markStartedAfterBoot(c: Context) = prefs(c).edit().putInt(KEY_STARTED_ON_BOOT, bootCount(c)).apply()

    fun markAppOpened(c: Context) {
        if (!prefs(c).contains(KEY_FIRST_BOOT)) prefs(c).edit().putInt(KEY_FIRST_BOOT, bootCount(c)).apply()
    }

    /** true = it did, false = it was blocked, null = can't tell (no restart since install, or too soon after one). */
    fun startsAfterRestart(c: Context): Boolean? {
        val current = bootCount(c)
        if (current < 0) return null
        if (prefs(c).getInt(KEY_STARTED_ON_BOOT, -1) == current) return true
        val noRestartYet = prefs(c).getInt(KEY_FIRST_BOOT, current) == current
        val broadcastMayBeLate = android.os.SystemClock.elapsedRealtime() < BROADCAST_GRACE_MS
        return if (noRestartYet || broadcastMayBeLate) null else false
    }
}
