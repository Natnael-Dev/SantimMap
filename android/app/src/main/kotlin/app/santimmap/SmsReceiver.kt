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
        SyncJob.plan(c)
        // Android 12 drops exact alarms without a word when the right to them is taken away.
        Daily.plan(c)
    }
}

class SyncJob : JobService() {
    companion object {
        /** Both are only used on the main thread. */
        private var running = false
        private var again = false

        fun plan(c: Context) {
            // Planning the job anew would stop the one that is reading now.
            if (running) {
                again = true
                return
            }
            // The wait gives the messaging app time to store the message.
            c.getSystemService(JobScheduler::class.java).schedule(
                JobInfo.Builder(1, ComponentName(c, SyncJob::class.java)).setMinimumLatency(2000).setOverrideDeadline(20000).build())
        }
    }

    private var run: Headless? = null

    private fun ended(): Boolean {
        running = false
        return again.also { again = false }
    }

    override fun onStartJob(p: JobParameters): Boolean {
        MainActivity.live?.let {
            it.invokeMethod("sms", null)
            return false
        }
        if (!Shared.canRead(this)) return false
        running = true
        run = Headless(applicationContext, "backgroundSync") {
            val more = ended()
            jobFinished(p, false)
            if (more) plan(applicationContext)
        }
        return true
    }

    override fun onStopJob(p: JobParameters): Boolean {
        run?.leave()
        ended()
        return true
    }
}

/** Runs one Dart function without a screen, then tells the caller. */
class Headless(c: Context, entry: String, private var done: (() -> Unit)?) {
    private var engine: FlutterEngine? = null

    init {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(c)
        loader.ensureInitializationComplete(c, null)
        val e = FlutterEngine(c)
        engine = e
        Shared.engines++
        MethodChannel(e.dartExecutor.binaryMessenger, "santimmap/native").setMethodCallHandler { call, result ->
            if (call.method == "backgroundDone") {
                result.success(null)
                if (engine != null) {
                    stop()
                    done?.invoke()
                }
            } else Shared.handle(c, call, result)
        }
        e.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(loader.findAppBundlePath(), entry))
    }

    /**
     * Android's time for this work is over. It is not cut off, because that could
     * leave the database in the middle of a change. It ends by itself, unheard.
     */
    fun leave() {
        done = null
    }

    private fun stop() {
        val e = engine ?: return
        engine = null
        Handler(Looper.getMainLooper()).post {
            e.destroy()
            Shared.engines--
        }
    }
}
