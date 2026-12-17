package com.notealarm.note_alarm

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.RelativeSizeSpan
import android.text.style.StyleSpan
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.window.OnBackInvokedDispatcher
import java.lang.ref.WeakReference

/** The ring screen: shows the whole reminder text, over the lock screen if needed. */
class AlarmActivity : Activity() {
    companion object {
        private var current: WeakReference<AlarmActivity>? = null

        fun intent(c: Context, id: Int): Intent = Intent(c, AlarmActivity::class.java)
            .putExtra(EXTRA_ALARM_ID, id)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

        /** Called by [AlarmService] when the sound stops. */
        fun ringingStopped(id: Int, close: Boolean) {
            val activity = current?.get() ?: return
            if (activity.alarmId != id) return
            if (close) {
                activity.finish()
            } else {
                activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        }
    }

    private var alarmId = -1
    private var isMedicine = false
    private lateinit var textView: TextView
    private lateinit var scrollView: ScrollView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        showOverLockScreen()
        setContentView(R.layout.activity_alarm)
        padForSystemBars(findViewById(R.id.root))
        textView = findViewById(R.id.text)
        scrollView = findViewById(R.id.scroll)
        findViewById<Button>(R.id.snooze).setOnClickListener { send(AlarmService.ACTION_SNOOZE) }
        findViewById<Button>(R.id.dismiss).setOnClickListener {
            send(if (isMedicine) AlarmService.ACTION_TAKEN else AlarmService.ACTION_DISMISS)
        }
        findViewById<Button>(R.id.skip).setOnClickListener { send(AlarmService.ACTION_SKIP) }
        if (Build.VERSION.SDK_INT >= 33) {
            onBackInvokedDispatcher.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT) { onBack() }
        }
        current = WeakReference(this)
        bind(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        bind(intent)
    }

    override fun onDestroy() {
        if (current?.get() === this) current = null
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() = onBack()

    /** While it rings, Back does nothing: the user has to pick Snooze or Dismiss. */
    private fun onBack() {
        if (AlarmService.ringingId != alarmId) finish()
    }

    private fun bind(intent: Intent) {
        alarmId = intent.getIntExtra(EXTRA_ALARM_ID, -1)
        val alarm = AlarmStore.get(this, alarmId)
        isMedicine = alarm?.isMedicine == true
        textView.text = when {
            alarm == null -> getString(R.string.default_text)
            isMedicine -> medicineText(alarm)
            else -> AlarmNotifications.displayText(this, alarm)
        }
        val medicineOnly = if (isMedicine) View.VISIBLE else View.GONE
        findViewById<View>(R.id.label).visibility = medicineOnly
        findViewById<View>(R.id.skip).visibility = medicineOnly
        findViewById<Button>(R.id.dismiss).apply {
            text = getString(if (isMedicine) R.string.took_it else R.string.dismiss)
            setBackgroundResource(if (isMedicine) R.drawable.alarm_button_taken else R.drawable.alarm_button_dismiss)
        }
        scrollView.scrollTo(0, 0)
        showSnoozeChoices()
        if (AlarmService.ringingId == alarmId) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    /** The medicine name in big bold letters, the dose under it, then the notes. */
    private fun medicineText(alarm: Alarm): CharSequence {
        val text = SpannableStringBuilder()
        fun append(part: String, vararg spans: Any) {
            val start = text.length
            text.append(part)
            spans.forEach { text.setSpan(it, start, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE) }
        }
        append(alarm.medicine.trim(), RelativeSizeSpan(1.5f), StyleSpan(android.graphics.Typeface.BOLD))
        if (alarm.dose.isNotBlank()) append("\n" + alarm.dose.trim(), RelativeSizeSpan(1.2f))
        if (alarm.text.isNotBlank()) append("\n\n" + alarm.text.trim())
        return text
    }

    /** The big button snoozes for the default length; the small row offers up to three others. */
    private fun showSnoozeChoices() {
        val default = AppSettings.snoozeMinutes(this)
        findViewById<Button>(R.id.snooze).text = getString(R.string.snooze, AppSettings.durationLabel(this, default))

        val row = findViewById<LinearLayout>(R.id.snooze_options)
        if (row.childCount > 1) row.removeViews(1, row.childCount - 1) // Keep the label.
        val density = resources.displayMetrics.density
        AppSettings.QUICK_SNOOZE_MINUTES.filter { it != default }.take(3).forEach { minutes ->
            val button = Button(this).apply {
                text = AppSettings.durationLabel(context, minutes)
                isAllCaps = false
                textSize = 15f
                setTextColor(Color.WHITE)
                setBackgroundResource(R.drawable.alarm_button_snooze)
                stateListAnimator = null
                minWidth = 0
                minimumWidth = 0
                minHeight = 0
                minimumHeight = 0
                setPadding(0, 0, 0, 0)
                setOnClickListener { send(AlarmService.ACTION_SNOOZE, minutes) }
            }
            val params = LinearLayout.LayoutParams(0, (48 * density).toInt(), 1f).apply {
                marginStart = (4 * density).toInt()
                marginEnd = (4 * density).toInt()
            }
            row.addView(button, params)
        }
    }

    private fun send(action: String, snoozeMinutes: Int = 0) {
        val intent = Intent(this, AlarmService::class.java).setAction(action).putExtra(EXTRA_ALARM_ID, alarmId)
        if (snoozeMinutes > 0) intent.putExtra(AlarmService.EXTRA_SNOOZE_MINUTES, snoozeMinutes)
        startService(intent)
        finish()
    }

    private fun showOverLockScreen() {
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
    }

    private fun padForSystemBars(root: View) {
        if (Build.VERSION.SDK_INT < 30) return
        window.setDecorFitsSystemWindows(false)
        val left = root.paddingLeft
        val top = root.paddingTop
        val right = root.paddingRight
        val bottom = root.paddingBottom
        root.setOnApplyWindowInsetsListener { v, insets ->
            val bars = insets.getInsets(WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout())
            v.setPadding(left + bars.left, top + bars.top, right + bars.right, bottom + bars.bottom)
            insets
        }
    }
}
