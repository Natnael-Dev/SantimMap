package app.santimmap

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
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
    private var engine: FlutterEngine? = null

    override fun onStartJob(p: JobParameters): Boolean {
        MainActivity.live?.let {
            it.invokeMethod("sms", null)
            return false
        }
        if (!Shared.canRead(this)) return false
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)
        val e = FlutterEngine(applicationContext)
        engine = e
        MethodChannel(e.dartExecutor.binaryMessenger, "santimmap/native").setMethodCallHandler { call, result ->
            if (call.method == "backgroundDone") {
                result.success(null)
                stop()
                jobFinished(p, false)
            } else Shared.handle(applicationContext, call, result)
        }
        e.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "backgroundSync"))
        return true
    }

    private fun stop() {
        val e = engine
        engine = null
        android.os.Handler(mainLooper).post { e?.destroy() }
    }

    override fun onStopJob(p: JobParameters): Boolean {
        stop()
        return true
    }
}
