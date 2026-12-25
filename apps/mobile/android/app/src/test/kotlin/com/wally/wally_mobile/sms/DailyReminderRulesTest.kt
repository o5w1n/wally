package com.wally.wally_mobile.sms

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant

class DailyReminderRulesTest {
    private val eightPm = 20 * 60

    private fun at(iso: String): Long = Instant.parse(iso).toEpochMilli()

    private fun shouldPost(
        now: String,
        minute: Int = eightPm,
        opened: String? = null,
        posted: String? = null,
        visible: Boolean = false,
    ) = DailyReminderRules.shouldPost(at(now), minute, opened?.let(::at), posted?.let(::at), visible)

    @Test
    fun nextRunIsTheNextFutureOccurrence() {
        val next = { now: String -> DailyReminderRules.nextRunAt(at(now), eightPm) }
        assertEquals(at("2026-12-24T20:00:00Z"), next("2026-12-24T19:59:59Z"))
        assertEquals(at("2026-12-25T20:00:00Z"), next("2026-12-24T20:00:00Z"))
        assertEquals(at("2027-01-01T20:00:00Z"), next("2026-12-31T21:30:00Z"))
        assertEquals(
            at("2026-12-25T00:00:00Z"),
            DailyReminderRules.nextRunAt(at("2026-12-24T00:00:00Z"), 0),
        )
    }

    @Test
    fun isGoneByMidnight() {
        assertEquals(4 * 3_600_000L, DailyReminderRules.untilMidnight(at("2026-12-24T20:00:00Z")))
        assertEquals(1L, DailyReminderRules.untilMidnight(at("2026-12-24T23:59:59.999Z")))
        assertEquals(24 * 3_600_000L, DailyReminderRules.untilMidnight(at("2026-12-25T00:00:00Z")))
    }

    @Test
    fun postsOnTimeOrLateTheSameDay() {
        assertTrue(shouldPost("2026-12-24T20:00:00Z"))
        assertTrue(shouldPost("2026-12-24T23:59:00Z"))
    }

    @Test
    fun skipsARunThatSlippedPastMidnight() {
        assertFalse(shouldPost("2026-12-25T07:00:00Z"))
    }

    @Test
    fun skipsOnlyWhenOpenedAfterTodaysTime() {
        assertFalse(shouldPost("2026-12-24T20:30:00Z", opened = "2026-12-24T20:00:00Z"))
        assertTrue(shouldPost("2026-12-24T20:30:00Z", opened = "2026-12-24T19:59:00Z"))
        assertTrue(shouldPost("2026-12-24T20:30:00Z", opened = "2026-12-23T21:00:00Z"))
        assertFalse(shouldPost("2026-12-24T20:30:00Z", visible = true))
    }

    @Test
    fun postsAtMostOnceADayEvenWhenTheTimeMovesLater() {
        val posted = "2026-12-24T20:05:00Z"
        assertFalse(shouldPost("2026-12-24T21:00:00Z", minute = 21 * 60, posted = posted))
        assertTrue(shouldPost("2026-12-25T21:00:00Z", minute = 21 * 60, posted = posted))
    }
}
