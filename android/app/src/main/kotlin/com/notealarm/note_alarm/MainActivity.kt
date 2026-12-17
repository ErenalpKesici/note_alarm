package com.notealarm.note_alarm

import android.Manifest
import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.LocaleManager
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.LocaleList
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale

class MainActivity : FlutterActivity() {
    companion object {
        private const val REQUEST_NOTIFICATIONS = 1
    }

    private fun testText() = buildString {
        append(getString(R.string.test_intro)).append("\n")
        (1..25).forEach { append(getString(R.string.test_line, it)).append("\n") }
        append("\n").append(getString(R.string.test_end))
    }

    private var permissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        AlarmNotifications.ensureChannels(this)
        BootCheck.markAppOpened(this)
        // Restores alarms if the system dropped them (force stop, blocked restart, cleaner apps...).
        AlarmScheduler.rescheduleAll(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "note_alarm/native")
            .setMethodCallHandler { call, result ->
                try {
                    handle(call, result)
                } catch (e: Exception) {
                    result.error("native", e.message, null)
                }
            }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "list" -> result.success(
                JSONArray(AlarmStore.all(this).filter { !it.test }.map { it.toJson(withNextTrigger = true) }).toString()
            )

            "save" -> {
                val incoming = Alarm.fromJson(JSONObject(call.arguments as String))
                val saved = AlarmStore.put(this, incoming.copy(snoozedUntil = null, test = false))
                AlarmScheduler.schedule(this, saved)
                result.success(saved.toJson(withNextTrigger = true).toString())
            }

            "delete" -> {
                val id = call.arguments as Int
                AlarmScheduler.cancel(this, id)
                AlarmStore.delete(this, id)
                result.success(null)
            }

            "setEnabled" -> {
                val id = call.argument<Int>("id")!!
                val enabled = call.argument<Boolean>("enabled")!!
                var alarm = AlarmStore.get(this, id)
                if (alarm == null) {
                    result.success(null)
                    return
                }
                alarm = alarm.copy(enabled = enabled, snoozedUntil = null)
                // Turning a past one-time alarm back on means "the next time it is that time".
                if (enabled && !alarm.repeating && alarm.nextTrigger() == null) {
                    alarm = alarm.copy(date = Alarm.nextDateFor(alarm.hour, alarm.minute))
                }
                AlarmStore.put(this, alarm)
                AlarmScheduler.schedule(this, alarm)
                result.success(alarm.toJson(withNextTrigger = true).toString())
            }

            "test" -> {
                val seconds = call.arguments as Int
                AlarmStore.all(this).filter { it.test }.forEach {
                    AlarmScheduler.cancel(this, it.id)
                    AlarmStore.delete(this, it.id)
                }
                val now = Calendar.getInstance()
                val alarm = AlarmStore.put(
                    this,
                    Alarm(
                        id = 0, text = testText(),
                        hour = now.get(Calendar.HOUR_OF_DAY), minute = now.get(Calendar.MINUTE),
                        date = Alarm.dateString(now), days = emptyList(), enabled = true,
                        snoozedUntil = System.currentTimeMillis() + seconds * 1000L, test = true,
                    ),
                )
                AlarmScheduler.schedule(this, alarm)
                result.success(null)
            }

            "doses" -> result.success(JSONArray(DoseLog.all(this).map { it.toJson() }).toString())

            // "I took it" / "Skip" from the app, for a dose due at dueAt (which may still be ahead).
            "logDose" -> {
                val id = call.argument<Int>("medId")!!
                val dueAt = call.argument<Number>("dueAt")?.toLong()
                val skipped = call.argument<Boolean>("skipped") ?: false
                val alarm = AlarmStore.get(this, id)
                if (alarm != null) {
                    DoseLog.record(this, alarm, dueAt, skipped)
                    // The reminder for this dose already went off: stop it and its snooze.
                    if (dueAt != null && alarm.dueAt == dueAt) {
                        val done = alarm.copy(dueAt = null, snoozedUntil = null)
                        AlarmStore.put(this, done)
                        AlarmScheduler.schedule(this, done)
                        AlarmNotifications.cancelMissed(this, id)
                        if (AlarmService.ringingId == id) {
                            startService(
                                Intent(this, AlarmService::class.java)
                                    .setAction(AlarmService.ACTION_DISMISS)
                                    .putExtra(EXTRA_ALARM_ID, id)
                            )
                        }
                    }
                }
                result.success(null)
            }

            "unlogDose" -> {
                DoseLog.remove(
                    this,
                    call.argument<Int>("medId")!!,
                    call.argument<Number>("dueAt")?.toLong(),
                    call.argument<Number>("at")!!.toLong(),
                )
                result.success(null)
            }

            // Per-app language (Android 13+): applies to the Flutter screens, the ring screen and notifications.
            "getLanguage" -> result.success(
                if (Build.VERSION.SDK_INT >= 33) {
                    getSystemService(LocaleManager::class.java).applicationLocales.toLanguageTags()
                } else {
                    ""
                }
            )

            "setLanguage" -> {
                if (Build.VERSION.SDK_INT >= 33) {
                    val tag = call.arguments as String
                    getSystemService(LocaleManager::class.java).applicationLocales =
                        if (tag.isEmpty()) LocaleList.getEmptyLocaleList() else LocaleList.forLanguageTags(tag)
                }
                result.success(null)
            }

            "getSnoozeMinutes" -> result.success(AppSettings.snoozeMinutes(this))
            "setSnoozeMinutes" -> {
                AppSettings.setSnoozeMinutes(this, call.arguments as Int)
                result.success(null)
            }

            "status" -> result.success(status())
            "requestNotifications" -> requestNotifications(result)
            "open" -> {
                open(call.arguments as String)
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    private fun status(): Map<String, Any?> {
        val sdk = Build.VERSION.SDK_INT
        val nm = getSystemService(NotificationManager::class.java)
        val permission = sdk < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        val channel = nm.getNotificationChannel(AlarmNotifications.CHANNEL_RING)
        return mapOf(
            "sdk" to sdk,
            "manufacturer" to Build.MANUFACTURER.lowercase(Locale.ROOT),
            "brand" to Build.BRAND.lowercase(Locale.ROOT),
            "notifications" to (permission && nm.areNotificationsEnabled() &&
                (channel == null || channel.importance >= NotificationManager.IMPORTANCE_HIGH)),
            "fullScreen" to (sdk < 34 || nm.canUseFullScreenIntent()),
            "overlay" to Settings.canDrawOverlays(this),
            "battery" to getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(packageName),
            "exactAlarm" to (sdk < 31 || getSystemService(AlarmManager::class.java).canScheduleExactAlarms()),
            "alarmVolume" to getSystemService(AudioManager::class.java).getStreamVolume(AudioManager.STREAM_ALARM),
            "miuiLockScreen" to miuiOp(10020),
            "miuiBackgroundStart" to miuiOp(10021),
            "startsAfterRestart" to BootCheck.startsAfterRestart(this),
        )
    }

    /**
     * Reads one of Xiaomi's own permission switches (10020 = show on lock screen,
     * 10021 = open new windows while running in the background). Null when it can't be read.
     */
    private fun miuiOp(op: Int): Boolean? {
        if (!Build.MANUFACTURER.equals("Xiaomi", ignoreCase = true)) return null
        return try {
            val ops = getSystemService(AppOpsManager::class.java)
            val method = AppOpsManager::class.java.getMethod(
                "checkOpNoThrow", Int::class.javaPrimitiveType, Int::class.javaPrimitiveType, String::class.java
            )
            method.invoke(ops, op, applicationInfo.uid, packageName) as Int == AppOpsManager.MODE_ALLOWED
        } catch (e: Exception) {
            null
        }
    }

    private fun requestNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        permissionResult?.success(false)
        permissionResult = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_NOTIFICATIONS)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_NOTIFICATIONS) {
            permissionResult?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            permissionResult = null
        }
    }

    /** Opens a settings screen, trying brand-specific screens first and falling back to App info. */
    private fun open(what: String) {
        val packageUri = Uri.parse("package:$packageName")
        val sdk = Build.VERSION.SDK_INT
        val candidates = when (what) {
            "notifications" -> listOf(
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            )
            "fullScreen" -> if (sdk >= 34) listOf(Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, packageUri)) else emptyList()
            "overlay" -> listOf(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, packageUri))
            "battery" -> listOf(
                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, packageUri),
                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
            )
            "exactAlarm" -> if (sdk >= 31) listOf(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, packageUri)) else emptyList()
            "sound" -> listOf(Intent(Settings.ACTION_SOUND_SETTINGS))
            "xiaomiAutostart" -> listOf(
                Intent().setComponent(
                    ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity")
                )
            )
            "xiaomiPermissions" -> listOf(
                Intent("miui.intent.action.APP_PERM_EDITOR")
                    .setClassName("com.miui.securitycenter", "com.miui.permcenter.permissions.PermissionsEditorActivity")
                    .putExtra("extra_pkgname", packageName),
                Intent("miui.intent.action.APP_PERM_EDITOR").putExtra("extra_pkgname", packageName),
            )
            else -> emptyList()
        } + Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri)

        for (intent in candidates) {
            try {
                startActivity(intent)
                return
            } catch (e: Exception) {
                // Not available on this phone: try the next one.
            }
        }
    }
}
