package com.sakithasamarathunga.costly

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity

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
}
