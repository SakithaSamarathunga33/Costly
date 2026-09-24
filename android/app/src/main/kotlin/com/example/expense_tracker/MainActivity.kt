package com.example.expense_tracker

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity, not FlutterActivity: local_auth's biometric prompt
// is a fragment and needs a FragmentActivity host.
class MainActivity : FlutterFragmentActivity()
