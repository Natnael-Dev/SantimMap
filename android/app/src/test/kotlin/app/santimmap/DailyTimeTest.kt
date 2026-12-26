package app.santimmap

import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.OffsetDateTime
import java.util.TimeZone

class DailyTimeTest {
    private val phone = TimeZone.getDefault()

    @After fun back() = TimeZone.setDefault(phone)

    private fun ms(s: String) = OffsetDateTime.parse(s).toInstant().toEpochMilli()
    private val at = DailyTime.USUAL
    private val minute = 60_000L

    @Test fun `half past nine in Ethiopia, in any time zone of the phone`() {
        for (z in listOf("Africa/Addis_Ababa", "America/New_York", "Asia/Tokyo", "Pacific/Kiritimati")) {
            TimeZone.setDefault(TimeZone.getTimeZone(z))
            assertEquals(ms("2026-12-26T18:30:00Z"), DailyTime.next(ms("2026-12-26T05:00:00Z"), at, 0, minute))
        }
    }

    @Test fun `the day turns at midnight in Ethiopia`() {
        assertEquals(DailyTime.day(ms("2026-12-26T23:59:59+03:00")) + 1, DailyTime.day(ms("2026-12-27T00:00:00+03:00")))
    }

    @Test fun `once a day, then tomorrow, also over a new year`() {
        val now = ms("2026-12-31T21:30:01+03:00")
        assertTrue(DailyTime.due(now, at, 0))
        assertFalse(DailyTime.due(now, at, DailyTime.day(now)))
        assertEquals(ms("2027-01-01T21:30:00+03:00"), DailyTime.next(now, at, DailyTime.day(now), minute))
    }

    @Test fun `a phone that was off catches up the same evening`() {
        val now = ms("2026-12-26T22:40:00+03:00")
        val told = DailyTime.day(now) - 1
        assertEquals(now + minute, DailyTime.next(now, at, told, minute))
        assertTrue(DailyTime.due(now + minute, at, told))
    }

    @Test fun `an alarm that comes after midnight says nothing about a day that has begun`() {
        val late = ms("2026-12-27T00:05:00+03:00")
        assertFalse(DailyTime.due(late, at, DailyTime.day(late) - 2))
        assertEquals(ms("2026-12-27T21:30:00+03:00"), DailyTime.next(late, at, 0, minute))
        // A second try that would fall after midnight waits for the next evening.
        assertEquals(ms("2026-12-27T21:30:00+03:00"), DailyTime.next(ms("2026-12-26T23:50:00+03:00"), at, 0, 15 * minute))
    }

    @Test fun `switching it on late in the evening starts tomorrow`() {
        val now = ms("2026-12-26T22:00:00+03:00")
        val told = DailyTime.toldAfterChange(now, at, 0)
        assertEquals(ms("2026-12-27T21:30:00+03:00"), DailyTime.next(now, at, told, minute))
        val early = ms("2026-12-26T20:00:00+03:00")
        assertEquals(0, DailyTime.toldAfterChange(early, at, 0))
    }

    @Test fun `a clock that was wrong and is set back does not stop the messages`() {
        val wrong = DailyTime.day(ms("2027-05-01T22:00:00+03:00"))
        assertTrue(DailyTime.due(ms("2026-12-26T21:30:00+03:00"), at, wrong))
    }
}
