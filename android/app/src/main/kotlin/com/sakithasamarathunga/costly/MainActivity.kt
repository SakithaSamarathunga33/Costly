package com.sakithasamarathunga.costly

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.provider.Telephony
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity, not FlutterActivity: local_auth's biometric prompt
// is a fragment and needs a FragmentActivity host.
class MainActivity : FlutterFragmentActivity() {
    private var pendingSmsPermission: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // A restored activity (process killed, reopened from Recents) is
        // recreated with the intent that first launched it. If that was the
        // home widget's + (costly://add), the add sheet would reopen unasked.
        val replayed = savedInstanceState != null ||
            (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        if (replayed && intent.data?.scheme == "costly") {
            intent = Intent(intent).apply {
                action = Intent.ACTION_MAIN
                data = null
            }
        }
        super.onCreate(savedInstanceState)
    }

    // AppLock turns FLAG_SECURE on while the app lock is enabled, so balances
    // never show in the Recents thumbnail or a screenshot.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "costly/secure")
            .setMethodCallHandler { call, result ->
                if (call.method == "set") {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        // Bank-SMS inbox (GitHub flavour only declares READ_SMS; on the Play
        // build Dart never calls this). Reads on demand, never in background.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "costly/sms")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> requestSmsPermission(result)
                    "readSince" -> readSmsSince(
                        (call.argument<Number>("since") ?: 0).toLong(),
                        call.argument<List<String>>("prefixes") ?: emptyList(),
                        result,
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasSmsPermission() = ContextCompat.checkSelfPermission(
        this, Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED

    private fun requestSmsPermission(result: MethodChannel.Result) {
        if (hasSmsPermission()) return result.success(true)
        pendingSmsPermission?.success(false)
        pendingSmsPermission = result
        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.READ_SMS), SMS_REQUEST)
    }

    @Deprecated("Deprecated in Java")
    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != SMS_REQUEST) return
        pendingSmsPermission?.success(
            grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        pendingSmsPermission = null
    }

    /** Inbox messages newer than [sinceMs] whose sender, letters and digits
     *  only, starts with one of the bank [prefixes] ("PABC ALERTS" → PABC...).
     *  Everything else (people, app OTPs, promotions) is dropped here, so it
     *  never reaches Dart. */
    private fun readSmsSince(sinceMs: Long, prefixes: List<String>, result: MethodChannel.Result) {
        if (!hasSmsPermission()) return result.error("denied", "READ_SMS not granted", null)
        Thread {
            try {
                val rows = ArrayList<Map<String, Any>>()
                contentResolver.query(
                    Telephony.Sms.Inbox.CONTENT_URI,
                    arrayOf(Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE),
                    "${Telephony.Sms.DATE} > ?", arrayOf(sinceMs.toString()),
                    "${Telephony.Sms.DATE} ASC",
                )?.use { c ->
                    while (c.moveToNext() && rows.size < MAX_SMS_ROWS) {
                        val sender = c.getString(0) ?: continue
                        val key = sender.uppercase().filter { it.isLetterOrDigit() }
                        if (key.none { it.isLetter() }) continue
                        if (prefixes.none { key.startsWith(it) }) continue
                        rows.add(mapOf(
                            "sender" to sender,
                            "body" to (c.getString(1) ?: ""),
                            "date" to c.getLong(2),
                        ))
                    }
                }
                runOnUiThread { result.success(rows) }
            } catch (e: Exception) {
                runOnUiThread { result.error("read_failed", e.message, null) }
            }
        }.start()
    }

    companion object {
        private const val SMS_REQUEST = 4801
        private const val MAX_SMS_ROWS = 5000
    }
}
