package com.notealarm.note_alarm

import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale

/**
 * One alarm. [days] holds ISO weekdays (1 = Monday ... 7 = Sunday); when it is empty the alarm
 * rings once, on [date] ("yyyy-MM-dd").
 *
 * A medicine is an alarm with a [medicine] name: it can ring at several times a day ([extraTimes]
 * on top of [hour]:[minute]) and its doses are recorded in [DoseLog].
 */
data class Alarm(
    val id: Int,
    val text: String,
    val hour: Int,
    val minute: Int,
    val date: String?,
    val days: List<Int>,
    val enabled: Boolean,
    val snoozedUntil: Long?,
    val test: Boolean = false,
    /** The time the system alarm was last set for; still in the past later means it was missed. */
    val scheduledFor: Long? = null,
    /** Medicine name; empty for a plain alarm. */
    val medicine: String = "",
    val dose: String = "",
    /** More times of day (minutes after midnight) on top of [hour]:[minute]. */
    val extraTimes: List<Int> = emptyList(),
    /** The dose time this medicine last rang for that hasn't been taken or skipped yet. */
    val dueAt: Long? = null,
) {
    val repeating get() = days.isNotEmpty()
    val isMedicine get() = medicine.isNotBlank()

    /** Every time of day it rings at, in minutes after midnight, earliest first. */
    val timesOfDay get() = (listOf(hour * 60 + minute) + extraTimes).distinct().sorted()

    /** Epoch millis of the next time this alarm should ring, or null if it never will. */
    fun nextTrigger(now: Long = System.currentTimeMillis()): Long? {
        if (!enabled) return null
        if (snoozedUntil != null && snoozedUntil > now) return snoozedUntil
        val cal = Calendar.getInstance()
        if (!repeating) {
            val parts = date?.split("-")?.mapNotNull { it.toIntOrNull() }
            if (parts == null || parts.size != 3) return null
            for (time in timesOfDay) {
                cal.set(parts[0], parts[1] - 1, parts[2], time / 60, time % 60, 0)
                cal.set(Calendar.MILLISECOND, 0)
                if (cal.timeInMillis > now) return cal.timeInMillis
            }
            return null
        }
        cal.timeInMillis = now
        for (i in 0..7) {
            if (isoWeekday(cal) in days) {
                for (time in timesOfDay) {
                    cal.set(Calendar.HOUR_OF_DAY, time / 60)
                    cal.set(Calendar.MINUTE, time % 60)
                    cal.set(Calendar.SECOND, 0)
                    cal.set(Calendar.MILLISECOND, 0)
                    if (cal.timeInMillis > now) return cal.timeInMillis
                }
            }
            cal.add(Calendar.DAY_OF_MONTH, 1)
        }
        return null
    }

    fun toJson(withNextTrigger: Boolean = false): JSONObject = JSONObject().apply {
        put("id", id)
        put("text", text)
        put("hour", hour)
        put("minute", minute)
        put("date", date ?: JSONObject.NULL)
        put("days", JSONArray(days))
        put("enabled", enabled)
        put("snoozedUntil", snoozedUntil ?: JSONObject.NULL)
        put("test", test)
        put("scheduledFor", scheduledFor ?: JSONObject.NULL)
        put("medicine", medicine)
        put("dose", dose)
        put("extraTimes", JSONArray(extraTimes))
        put("dueAt", dueAt ?: JSONObject.NULL)
        if (withNextTrigger) put("nextTrigger", nextTrigger() ?: JSONObject.NULL)
    }

    companion object {
        fun fromJson(o: JSONObject) = Alarm(
            id = o.optInt("id", 0),
            text = o.optString("text", ""),
            hour = o.getInt("hour"),
            minute = o.getInt("minute"),
            date = if (o.isNull("date")) null else o.getString("date"),
            days = o.optJSONArray("days")?.let { a -> (0 until a.length()).map { a.getInt(it) } }
                ?: emptyList(),
            enabled = o.optBoolean("enabled", true),
            snoozedUntil = if (o.isNull("snoozedUntil")) null else o.getLong("snoozedUntil"),
            test = o.optBoolean("test", false),
            scheduledFor = if (o.isNull("scheduledFor")) null else o.getLong("scheduledFor"),
            medicine = o.optString("medicine", ""),
            dose = o.optString("dose", ""),
            extraTimes = o.optJSONArray("extraTimes")?.let { a -> (0 until a.length()).map { a.getInt(it) } }
                ?: emptyList(),
            dueAt = if (o.isNull("dueAt")) null else o.getLong("dueAt"),
        )

        /** Calendar.DAY_OF_WEEK (Sunday = 1) to ISO (Monday = 1 ... Sunday = 7). */
        fun isoWeekday(cal: Calendar) = (cal.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1

        fun dateString(cal: Calendar): String = String.format(
            Locale.ROOT, "%04d-%02d-%02d",
            cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH),
        )

        /** Today's date if [hour]:[minute] is still ahead today, otherwise tomorrow's. */
        fun nextDateFor(hour: Int, minute: Int): String {
            val now = System.currentTimeMillis()
            val cal = Calendar.getInstance().apply {
                timeInMillis = now
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            if (cal.timeInMillis <= now) cal.add(Calendar.DAY_OF_MONTH, 1)
            return dateString(cal)
        }
    }
}

/** Alarms live in SharedPreferences so the alarm receiver and boot receiver can read them without Flutter. */
object AlarmStore {
    private const val PREFS = "note_alarm_store"
    private const val KEY_ALARMS = "alarms"
    private const val KEY_NEXT_ID = "next_id"

    private fun prefs(c: android.content.Context) =
        c.getSharedPreferences(PREFS, android.content.Context.MODE_PRIVATE)

    @Synchronized
    fun all(c: android.content.Context): List<Alarm> {
        val raw = prefs(c).getString(KEY_ALARMS, null) ?: return emptyList()
        val array = JSONArray(raw)
        return (0 until array.length()).map { Alarm.fromJson(array.getJSONObject(it)) }
    }

    @Synchronized
    fun get(c: android.content.Context, id: Int): Alarm? = all(c).find { it.id == id }

    /** Inserts or replaces; an alarm with id <= 0 gets a new id. Returns what was stored. */
    @Synchronized
    fun put(c: android.content.Context, alarm: Alarm): Alarm {
        val stored = if (alarm.id > 0) alarm else alarm.copy(id = newId(c))
        val list = all(c).toMutableList()
        val index = list.indexOfFirst { it.id == stored.id }
        if (index >= 0) list[index] = stored else list.add(stored)
        save(c, list)
        return stored
    }

    @Synchronized
    fun delete(c: android.content.Context, id: Int) = save(c, all(c).filter { it.id != id })

    /** Only touches an alarm that still exists, so it can't bring back a deleted one. */
    @Synchronized
    fun setScheduledFor(c: android.content.Context, id: Int, at: Long?) {
        val list = all(c).toMutableList()
        val index = list.indexOfFirst { it.id == id }
        if (index < 0 || list[index].scheduledFor == at) return
        list[index] = list[index].copy(scheduledFor = at)
        save(c, list)
    }

    private fun save(c: android.content.Context, list: List<Alarm>) {
        prefs(c).edit().putString(KEY_ALARMS, JSONArray(list.map { it.toJson() }).toString()).commit()
    }

    private fun newId(c: android.content.Context): Int {
        val id = prefs(c).getInt(KEY_NEXT_ID, 1)
        prefs(c).edit().putInt(KEY_NEXT_ID, id + 1).commit()
        return id
    }
}
