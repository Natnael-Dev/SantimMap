package app.santimmap

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper

/** The daily spending message. The time is always Ethiopian time, wherever the phone is. */
class Daily : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        // Woken by the alarm, a restart, an app update or a new clock time. All do the
        // same: tell what is due, and plan the next one. After a restart this does not
        // wait for a new alarm, because Android 9 to 11 allow an app that is rarely
        // opened only one in an hour.
        val p = c.getSharedPreferences(NAME, 0)
        val now = System.currentTimeMillis()
        val due = p.getBoolean("on", false) && DailyTime.due(now, minutes(c), p.getLong("told", 0))
        // Planned first: if the message fails now, this tries again tonight.
        plan(c, RETRY)
        if (!due || state(c) == "blocked") return
        MainActivity.live?.let { return it.invokeMethod("daily", null) }
        val wait = goAsync()
        var open = true
        val finish = {
            if (open) {
                open = false
                wait.finish()
            }
        }
        val run = Headless(c.applicationContext, "dailySummary", finish)
        Handler(Looper.getMainLooper()).postDelayed({
            run.leave()
            finish()
        }, 50000)
    }

    companion object {
        const val NAME = "daily"
        private const val FIRE = "app.santimmap.DAILY"
        private const val SOON = 60_000L
        private const val RETRY = 15 * 60_000L

        /** Version 1.1 stored 18:00 for everyone. That stands for the usual time until the app is opened. */
        private fun minutes(c: Context): Int = c.getSharedPreferences(NAME, 0).run {
            val at = getInt("at", DailyTime.USUAL)
            if (at == 1080 && !getBoolean("chosen", false)) DailyTime.USUAL else at
        }

        fun set(c: Context, on: Boolean, minutes: Int) {
            val p = c.getSharedPreferences(NAME, 0)
            val change = on && (!p.getBoolean("on", false) || p.getInt("at", minutes) != minutes)
            val told = p.getLong("told", 0)
            p.edit().putBoolean("on", on).putInt("at", minutes).putBoolean("chosen", true)
                .putLong("told", if (change) DailyTime.toldAfterChange(System.currentTimeMillis(), minutes, told) else told).apply()
            plan(c, SOON)
        }

        /** False when today's message was already shown. Otherwise it counts as shown from now on. */
        fun claim(c: Context): Boolean {
            val p = c.getSharedPreferences(NAME, 0)
            val today = DailyTime.day(System.currentTimeMillis())
            if (p.getLong("told", 0) == today) return false
            // Written at once: the process may end right after the message.
            p.edit().putLong("told", today).commit()
            plan(c, SOON)
            return true
        }

        private fun exact(c: Context) = Build.VERSION.SDK_INT < 31 || c.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()

        /** Tells the settings page whether Android will show the message, and on time. */
        fun state(c: Context): String {
            val m = c.getSystemService(NotificationManager::class.java)
            val off = !m.areNotificationsEnabled() || m.getNotificationChannel(NAME)?.importance == NotificationManager.IMPORTANCE_NONE
            return if (off) "blocked" else if (exact(c)) "exact" else "late"
        }

        fun plan(c: Context, soon: Long = SOON) {
            val m = c.getSystemService(AlarmManager::class.java)
            val p = c.getSharedPreferences(NAME, 0)
            val go = PendingIntent.getBroadcast(c, 0, Intent(c, Daily::class.java).setAction(FIRE), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            m.cancel(go)
            if (!p.getBoolean("on", false)) return
            val at = DailyTime.next(System.currentTimeMillis(), minutes(c), p.getLong("told", 0), soon)
            try {
                if (exact(c)) return m.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, go)
            } catch (_: SecurityException) {
                // The right to exact times was taken away between the question and the call.
            }
            m.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, go)
        }
    }
}
