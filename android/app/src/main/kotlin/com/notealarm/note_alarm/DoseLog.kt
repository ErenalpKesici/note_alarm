package com.notealarm.note_alarm

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * One taken (or skipped) dose of a medicine. Name and dose are copied in, so the history stays
 * readable after the medicine is changed or deleted.
 */
data class Dose(
    val medId: Int,
    val medicine: String,
    val dose: String,
    /** The scheduled time this dose was for; null for a dose that wasn't on the schedule. */
    val dueAt: Long?,
    /** When it was taken or skipped. */
    val at: Long,
    val skipped: Boolean,
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("medId", medId)
        put("medicine", medicine)
        put("dose", dose)
        put("dueAt", dueAt ?: JSONObject.NULL)
        put("at", at)
        put("skipped", skipped)
    }

    companion object {
        fun fromJson(o: JSONObject) = Dose(
            medId = o.getInt("medId"),
            medicine = o.optString("medicine", ""),
            dose = o.optString("dose", ""),
            dueAt = if (o.isNull("dueAt")) null else o.getLong("dueAt"),
            at = o.getLong("at"),
            skipped = o.optBoolean("skipped", false),
        )
    }
}

/** Every recorded dose, oldest first. Kept in SharedPreferences like the alarms, for a year. */
object DoseLog {
    private const val PREFS = "note_alarm_doses"
    private const val KEY_DOSES = "doses"
    private const val KEEP_MS = 366L * 24 * 60 * 60 * 1000

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    @Synchronized
    fun all(c: Context): List<Dose> {
        val raw = prefs(c).getString(KEY_DOSES, null) ?: return emptyList()
        val array = JSONArray(raw)
        return (0 until array.length()).map { Dose.fromJson(array.getJSONObject(it)) }
    }

    /** Whether the dose of [medId] due at [dueAt] was already taken or skipped. */
    @Synchronized
    fun has(c: Context, medId: Int, dueAt: Long?): Boolean =
        dueAt != null && all(c).any { it.medId == medId && it.dueAt == dueAt }

    /** Records a dose; one already recorded for the same scheduled time is replaced. */
    @Synchronized
    fun add(c: Context, dose: Dose) {
        val cutoff = System.currentTimeMillis() - KEEP_MS
        val list = all(c).filter { it.at >= cutoff && !(dose.dueAt != null && it.medId == dose.medId && it.dueAt == dose.dueAt) }
        save(c, (list + dose).sortedBy { it.at })
    }

    /** Removes the entry for [medId] due at [dueAt], or, when [dueAt] is null, the one recorded at [at]. */
    @Synchronized
    fun remove(c: Context, medId: Int, dueAt: Long?, at: Long) =
        save(c, all(c).filter { !(it.medId == medId && if (dueAt != null) it.dueAt == dueAt else it.at == at) })

    fun record(c: Context, alarm: Alarm, dueAt: Long?, skipped: Boolean) = add(
        c, Dose(alarm.id, alarm.medicine.trim(), alarm.dose.trim(), dueAt, System.currentTimeMillis(), skipped),
    )

    private fun save(c: Context, list: List<Dose>) {
        prefs(c).edit().putString(KEY_DOSES, JSONArray(list.map { it.toJson() }).toString()).commit()
    }
}
