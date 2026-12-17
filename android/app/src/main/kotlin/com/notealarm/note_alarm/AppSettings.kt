package com.notealarm.note_alarm

import android.content.Context

/** App-wide settings, readable by the ring screen and service without Flutter. */
object AppSettings {
    private const val PREFS = "note_alarm_settings"
    private const val KEY_SNOOZE_MINUTES = "snooze_minutes"
    private const val DEFAULT_SNOOZE_MINUTES = 60

    /** Offered on the ring screen next to the default snooze. */
    val QUICK_SNOOZE_MINUTES = listOf(10, 30, 60, 180)

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun snoozeMinutes(c: Context) = prefs(c).getInt(KEY_SNOOZE_MINUTES, DEFAULT_SNOOZE_MINUTES)

    fun setSnoozeMinutes(c: Context, minutes: Int) = prefs(c).edit().putInt(KEY_SNOOZE_MINUTES, minutes).apply()

    /** "10 min" / "10 dk", "1 h" / "1 sa". */
    fun durationLabel(c: Context, minutes: Int): String =
        if (minutes >= 60 && minutes % 60 == 0) {
            c.getString(R.string.duration_hours, minutes / 60)
        } else {
            c.getString(R.string.duration_minutes, minutes)
        }
}
