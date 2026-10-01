package com.sakithasamarathunga.costly

import android.content.Intent
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity, not FlutterActivity: local_auth's biometric prompt
// is a fragment and needs a FragmentActivity host.
class MainActivity : FlutterFragmentActivity() {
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
    }
}
