package app.santimmap

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Telephony
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread
import java.time.LocalDate

/** Calls that work with or without a screen. Message text is never logged. */
object Shared {
    /** How many parts of the app run Dart code now, with or without a screen. Main thread only. */
    var engines = 0

    fun canRead(c: Context) = c.checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED

    fun normal(s: String) = s.lowercase().replace(Regex("\\s+"), "")

    fun handle(c: Context, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "canReadSms" -> result.success(canRead(c))
            "readInbox" -> {
                val senders = call.argument<List<String>>("senders")!!.toSet()
                val since = call.argument<Number>("since")!!.toLong()
                work(result) { inbox(c, senders, since) }
            }
            "senders" -> work(result) { senders(c) }
            "notify" -> {
                result.success(notify(c, call.argument<String>("title")!!, call.argument<String>("text")!!, call.argument<String>("kind")!!))
            }
            "setDaily" -> {
                Daily.set(c, call.argument<Boolean>("on")!!, call.argument<Int>("minutes")!!)
                result.success(null)
            }
            "alone" -> result.success(engines == 1)
            "clearNotices" -> {
                c.getSystemService(NotificationManager::class.java).cancelAll()
                result.success(null)
            }
            "dailyState" -> result.success(Daily.state(c))
            "setWidget" -> {
                c.getSharedPreferences("widget", 0).edit().clear()
                    .putString("in", call.argument<String>("in")).putString("out", call.argument<String>("out"))
                    .putLong("day", LocalDate.now().toEpochDay()).apply()
                BalanceWidget.refresh(c)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun work(result: MethodChannel.Result, job: () -> Any) {
        val main = Handler(Looper.getMainLooper())
        thread {
            val r = try {
                Result.success(job())
            } catch (e: Exception) {
                Result.failure(e)
            }
            main.post { r.fold({ result.success(it) }, { result.error("inbox", it.javaClass.simpleName, null) }) }
        }
    }

    private fun inbox(c: Context, senders: Set<String>, since: Long): List<Map<String, Any>> {
        val out = ArrayList<Map<String, Any>>()
        if (!canRead(c)) return out
        val cols = arrayOf(Telephony.Sms.ADDRESS, Telephony.Sms.DATE, Telephony.Sms.BODY)
        c.contentResolver.query(Telephony.Sms.Inbox.CONTENT_URI, cols, "date >= ?", arrayOf("$since"), "date ASC")?.use {
            while (it.moveToNext()) {
                val sender = it.getString(0) ?: continue
                if (normal(sender) !in senders) continue
                out.add(mapOf("sender" to sender, "at" to it.getLong(1), "body" to (it.getString(2) ?: "")))
            }
        }
        return out
    }

    private fun senders(c: Context): List<Map<String, Any>> {
        val count = LinkedHashMap<String, Int>()
        val last = HashMap<String, Long>()
        if (!canRead(c)) return emptyList()
        val cols = arrayOf(Telephony.Sms.ADDRESS, Telephony.Sms.DATE)
        c.contentResolver.query(Telephony.Sms.Inbox.CONTENT_URI, cols, null, null, "date DESC")?.use {
            while (it.moveToNext()) {
                val s = it.getString(0) ?: continue
                // Leave out people's phone numbers. Banks use names or short codes.
                if (s.count { ch -> ch.isDigit() } >= 7) continue
                count[s] = (count[s] ?: 0) + 1
                if (s !in last) last[s] = it.getLong(1)
            }
        }
        return count.map { mapOf("name" to it.key, "count" to it.value, "last" to last[it.key]!!) }
    }

    private fun notify(c: Context, title: String, text: String, kind: String): Boolean {
        val m = c.getSystemService(NotificationManager::class.java)
        val (id, name) = when (kind) {
            "daily" -> 2 to R.string.channel_daily
            "budget" -> 3 to R.string.channel_budget
            else -> 1 to R.string.channel
        }
        m.createNotificationChannel(NotificationChannel(kind, c.getString(name), NotificationManager.IMPORTANCE_DEFAULT))
        if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        // What Android will not show does not count as told.
        if (!m.areNotificationsEnabled() || m.getNotificationChannel(kind)?.importance == NotificationManager.IMPORTANCE_NONE) return false
        // Already told today by another part of the app.
        if (kind == "daily" && !Daily.claim(c)) return true
        val hidden = Notification.Builder(c, kind).setSmallIcon(R.drawable.ic_mark).setContentTitle(c.getString(R.string.app_name)).build()
        val n = Notification.Builder(c, kind).setSmallIcon(R.drawable.ic_mark).setContentTitle(title)
            .setVisibility(Notification.VISIBILITY_PRIVATE).setPublicVersion(hidden).setAutoCancel(true).setContentIntent(open(c))
        if (text.isNotEmpty()) n.setContentText(text).setStyle(Notification.BigTextStyle().bigText(text))
        m.notify(id, n.build())
        return true
    }

    fun open(c: Context): PendingIntent =
        PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE)
}
