package app.santimmap

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.content.Intent
import android.hardware.biometrics.BiometricManager.Authenticators
import android.hardware.biometrics.BiometricPrompt
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    companion object {
        /** Set while the app is on screen, so a new message updates it directly. */
        @Volatile var live: MethodChannel? = null
        private const val SMS = 1
        private const val NOTIFY = 2
        private const val SAVE = 3
        private const val OPEN = 4
        private const val UNLOCK = 5
        private const val MAX_FILE = 64 * 1024 * 1024
    }

    private var channel: MethodChannel? = null
    private val waiting = HashMap<Int, MethodChannel.Result>()
    private var toSave: ByteArray? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        Shared.engines++
        val c = MethodChannel(engine.dartExecutor.binaryMessenger, "santimmap/native")
        channel = c
        c.setMethodCallHandler { call, result ->
            when (call.method) {
                "askSms" -> ask(SMS, arrayOf(Manifest.permission.READ_SMS, Manifest.permission.RECEIVE_SMS), result)
                "askNotify" ->
                    if (Build.VERSION.SDK_INT >= 33) ask(NOTIFY, arrayOf(Manifest.permission.POST_NOTIFICATIONS), result)
                    else result.success(true)
                "openSettings" -> {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    result.success(null)
                }
                "openExactTime" -> {
                    val app = Uri.parse("package:$packageName")
                    try {
                        startActivity(Intent(if (Build.VERSION.SDK_INT >= 31) Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM else Settings.ACTION_APPLICATION_DETAILS_SETTINGS, app))
                    } catch (_: Exception) {
                        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, app))
                    }
                    result.success(null)
                }
                "saveFile" -> {
                    toSave = call.argument<ByteArray>("bytes")
                    start(SAVE, Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
                        .setType("application/octet-stream").putExtra(Intent.EXTRA_TITLE, call.argument<String>("name")), result)
                }
                "openFile" -> start(OPEN, Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"), result)
                "hasDeviceLock" -> result.success(getSystemService(KeyguardManager::class.java).isDeviceSecure)
                "unlock" -> unlock(call.argument<String>("title")!!, result)
                "setPrivate" -> {
                    if (call.argument<Boolean>("on") == true) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    result.success(null)
                }
                "openLink" -> {
                    val uri = Uri.parse(call.argument<String>("url"))
                    if (uri.scheme == "https") {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, uri))
                        } catch (_: Exception) {
                        }
                    }
                    result.success(null)
                }
                else -> Shared.handle(applicationContext, call, result)
            }
        }
    }

    override fun cleanUpFlutterEngine(engine: FlutterEngine) {
        super.cleanUpFlutterEngine(engine)
        Shared.engines--
    }

    /** The phone's own fingerprint, face or PIN check. */
    private fun unlock(title: String, result: MethodChannel.Result) {
        val guard = getSystemService(KeyguardManager::class.java)
        // No screen lock on the phone means there is nothing to check against.
        if (!guard.isDeviceSecure) return result.success(true)
        if (Build.VERSION.SDK_INT >= 30) {
            var open = true
            val answer = { ok: Boolean ->
                if (open) {
                    open = false
                    result.success(ok)
                }
            }
            BiometricPrompt.Builder(this).setTitle(title)
                .setAllowedAuthenticators(Authenticators.BIOMETRIC_WEAK or Authenticators.DEVICE_CREDENTIAL).build()
                .authenticate(CancellationSignal(), mainExecutor, object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult?) = answer(true)
                    override fun onAuthenticationError(code: Int, message: CharSequence?) = answer(false)
                })
            return
        }
        @Suppress("DEPRECATION")
        val i = guard.createConfirmDeviceCredentialIntent(title, null)
        if (i == null) result.success(true) else start(UNLOCK, i, result)
    }

    private fun ask(code: Int, permissions: Array<String>, result: MethodChannel.Result) {
        waiting.remove(code)?.success(false)
        waiting[code] = result
        requestPermissions(permissions, code)
    }

    private fun start(code: Int, intent: Intent, result: MethodChannel.Result) {
        waiting.remove(code)?.success(null)
        waiting[code] = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, code)
        } catch (_: Exception) {
            waiting.remove(code)?.success(null)
        }
    }

    override fun onRequestPermissionsResult(code: Int, names: Array<out String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, names, grants)
        waiting.remove(code)?.success(grants.isNotEmpty() && grants.all { it == 0 })
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(code: Int, status: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(code, status, data)
        val result = waiting.remove(code) ?: return
        val uri = data?.data
        when (code) {
            UNLOCK -> result.success(status == Activity.RESULT_OK)
            SAVE -> {
                val bytes = toSave
                toSave = null
                if (status != Activity.RESULT_OK || uri == null || bytes == null) return result.success(false)
                thread {
                    val ok = try {
                        contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes) }
                        true
                    } catch (_: Exception) {
                        false
                    }
                    runOnUiThread { result.success(ok) }
                }
            }
            OPEN -> {
                if (status != Activity.RESULT_OK || uri == null) return result.success(null)
                thread {
                    val bytes = try {
                        contentResolver.openInputStream(uri)!!.use { s ->
                            val out = java.io.ByteArrayOutputStream()
                            val part = ByteArray(65536)
                            while (true) {
                                val n = s.read(part)
                                if (n < 0) break
                                out.write(part, 0, n)
                                if (out.size() > MAX_FILE) throw IllegalStateException("too large")
                            }
                            out.toByteArray()
                        }
                    } catch (_: Exception) {
                        ByteArray(0)
                    }
                    runOnUiThread { result.success(bytes) }
                }
            }
        }
    }

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        // Without this Android draws a green frame around the app after a key press.
        findViewById<android.view.View>(FLUTTER_VIEW_ID)?.defaultFocusHighlightEnabled = false
        // Hidden from the recent-apps screen until the app has read its lock setting.
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }

    override fun onStart() {
        super.onStart()
        live = channel
    }

    override fun onStop() {
        live = null
        super.onStop()
    }
}
