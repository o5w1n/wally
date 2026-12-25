package com.wally.wally_mobile.sms

import android.content.Context

/** What the headless Dart entrypoint asks to be shown. */
data class DailyReminderContent(val title: String, val target: String)

/** When the daily reminder runs and whether it still applies (§6.6), in Africa/Accra (UTC+0). */
object DailyReminderRules {
    private const val MINUTE_MS = 60_000L
    private const val DAY_MS = 24L * 60L * MINUTE_MS
    const val LAST_MINUTE_OF_DAY = 24 * 60 - 1

    private fun dueToday(nowMs: Long, minuteOfDay: Int): Long =
        nowMs - nowMs.mod(DAY_MS) + minuteOfDay * MINUTE_MS

    fun nextRunAt(nowMs: Long, minuteOfDay: Int): Long {
        val due = dueToday(nowMs, minuteOfDay)
        return if (due > nowMs) due else due + DAY_MS
    }

    fun untilMidnight(nowMs: Long): Long = DAY_MS - nowMs.mod(DAY_MS)

    fun shouldPost(
        nowMs: Long,
        minuteOfDay: Int,
        lastOpenedAtMs: Long?,
        lastPostedAtMs: Long?,
        appVisible: Boolean,
    ): Boolean {
        val due = dueToday(nowMs, minuteOfDay)
        // Before today's time means yesterday's run slipped past midnight.
        if (appVisible || nowMs < due) return false
        if (lastOpenedAtMs != null && lastOpenedAtMs >= due) return false
        return lastPostedAtMs == null || lastPostedAtMs.floorDiv(DAY_MS) != nowMs.floorDiv(DAY_MS)
    }
}

/** Times the worker needs before it starts Dart. Holds no ledger data. */
class DailyReminderStore(context: Context) {
    private val prefs = (context.applicationContext ?: context)
        .getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    /** The scheduled time, or null while the reminder is off. */
    var minuteOfDay: Int?
        get() = if (prefs.contains(KEY_MINUTE)) prefs.getInt(KEY_MINUTE, 0) else null
        set(value) {
            prefs.edit().apply {
                if (value == null) remove(KEY_MINUTE) else putInt(KEY_MINUTE, value)
            }.apply()
        }

    fun markOpened(nowMs: Long) = prefs.edit().putLong(KEY_LAST_OPENED, nowMs).apply()

    fun markPosted(nowMs: Long) = prefs.edit().putLong(KEY_LAST_POSTED, nowMs).apply()

    fun shouldPost(nowMs: Long, appVisible: Boolean): Boolean {
        val minute = minuteOfDay ?: return false
        return DailyReminderRules.shouldPost(
            nowMs = nowMs,
            minuteOfDay = minute,
            lastOpenedAtMs = readTime(KEY_LAST_OPENED),
            lastPostedAtMs = readTime(KEY_LAST_POSTED),
            appVisible = appVisible,
        )
    }

    private fun readTime(key: String): Long? =
        if (prefs.contains(key)) prefs.getLong(key, 0L) else null

    private companion object {
        const val PREFS_NAME = "wally_daily_reminder"
        const val KEY_MINUTE = "minute_of_day"
        const val KEY_LAST_OPENED = "last_opened_ms"
        const val KEY_LAST_POSTED = "last_posted_ms"
    }
}
