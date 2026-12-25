package app.santimmap

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import java.util.Calendar
import java.util.TimeZone

/** The daily spending message. The time is always Ethiopian time, wherever the phone is. */
class Daily : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        plan(c)
        // Restart, app update and clock changes only need a new plan.
        if (i.action != FIRE || !c.getSharedPreferences(NAME, 0).getBoolean("on", false)) return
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
            if (open) run.stop()
            finish()
        }, 50000)
    }

    companion object {
        private const val NAME = "daily"
        private const val FIRE = "app.santimmap.DAILY"

        fun set(c: Context, on: Boolean, minutes: Int) {
            c.getSharedPreferences(NAME, 0).edit().putBoolean("on", on).putInt("at", minutes).apply()
            plan(c)
        }

        fun next(now: Long, minutes: Int): Long = Calendar.getInstance(TimeZone.getTimeZone("Africa/Addis_Ababa")).run {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, minutes / 60)
            set(Calendar.MINUTE, minutes % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= now) add(Calendar.DATE, 1)
            timeInMillis
        }

        fun plan(c: Context) {
            val m = c.getSystemService(AlarmManager::class.java)
            val p = c.getSharedPreferences(NAME, 0)
            val go = PendingIntent.getBroadcast(c, 0, Intent(c, Daily::class.java).setAction(FIRE), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            m.cancel(go)
            if (!p.getBoolean("on", false)) return
            val at = next(System.currentTimeMillis(), p.getInt("at", 1080))
            if (Build.VERSION.SDK_INT < 31 || m.canScheduleExactAlarms()) m.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, go)
            else m.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, go)
        }
    }
}
