package app.santimmap

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.Telephony
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/** Only says that a message came. The text is read later from the phone's own inbox. */
class SmsReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (i.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        // The wait gives the messaging app time to store the message.
        c.getSystemService(JobScheduler::class.java).schedule(
            JobInfo.Builder(1, ComponentName(c, SyncJob::class.java)).setMinimumLatency(2000).setOverrideDeadline(20000).build())
    }
}

class SyncJob : JobService() {
    private var run: Headless? = null

    override fun onStartJob(p: JobParameters): Boolean {
        MainActivity.live?.let {
            it.invokeMethod("sms", null)
            return false
        }
        if (!Shared.canRead(this)) return false
        run = Headless(applicationContext, "backgroundSync") { jobFinished(p, false) }
        return true
    }

    override fun onStopJob(p: JobParameters): Boolean {
        run?.stop()
        return true
    }
}

/** Runs one Dart function without a screen, then tells the caller. */
class Headless(c: Context, entry: String, private val done: () -> Unit) {
    private var engine: FlutterEngine? = null

    init {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(c)
        loader.ensureInitializationComplete(c, null)
        val e = FlutterEngine(c)
        engine = e
        MethodChannel(e.dartExecutor.binaryMessenger, "santimmap/native").setMethodCallHandler { call, result ->
            if (call.method == "backgroundDone") {
                result.success(null)
                if (engine != null) {
                    stop()
                    done()
                }
            } else Shared.handle(c, call, result)
        }
        e.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(loader.findAppBundlePath(), entry))
    }

    fun stop() {
        val e = engine
        engine = null
        Handler(Looper.getMainLooper()).post { e?.destroy() }
    }
}
