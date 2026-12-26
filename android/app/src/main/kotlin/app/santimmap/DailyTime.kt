package app.santimmap

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId

/** When the daily message is due. Only arithmetic, so that it can be tested without a phone. */
object DailyTime {
    /** Half past nine in the evening. */
    const val USUAL = 21 * 60 + 30
    private val ETHIOPIA: ZoneId = ZoneId.of("Africa/Addis_Ababa")

    /** The day in Ethiopia, wherever the phone is. */
    fun day(now: Long): Long = Instant.ofEpochMilli(now).atZone(ETHIOPIA).toLocalDate().toEpochDay()

    private fun at(day: Long, minutes: Int): Long =
        LocalDate.ofEpochDay(day).atStartOfDay(ETHIOPIA).toInstant().toEpochMilli() + minutes * 60_000L

    /** True after the time of day has passed and before midnight, if [told] is not today. */
    fun due(now: Long, minutes: Int, told: Long): Boolean = day(now).let { told != it && now >= at(it, minutes) }

    /** The next time to wake up. A message that was missed today is tried again after [soon]. */
    fun next(now: Long, minutes: Int, told: Long, soon: Long): Long {
        val today = day(now)
        return when {
            now < at(today, minutes) -> at(today, minutes)
            told != today && day(now + soon) == today -> now + soon
            else -> at(today + 1, minutes)
        }
    }

    /** After a change of setting, a time that has already passed today waits for tomorrow. */
    fun toldAfterChange(now: Long, minutes: Int, told: Long): Long = if (due(now, minutes, told)) day(now) else told
}
