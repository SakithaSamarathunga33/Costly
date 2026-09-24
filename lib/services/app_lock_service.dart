import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app-lock setting and the system check behind it.
///
/// Off by default. Unlocking accepts fingerprint, face or the phone's own
/// screen lock, so a phone without biometrics still works.
class AppLock {
  AppLock._();

  static const _key = 'app_lock_enabled';
  static final _auth = LocalAuthentication();

  /// Drives `AppLockGate` in `main.dart`.
  static final enabled = ValueNotifier<bool>(false);

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    enabled.value = prefs.getBool(_key) ?? false;
  }

  /// Shows the system prompt. False on cancel, failure or no support.
  static Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Unlock Costly',
        // Keeps the prompt alive if the user briefly leaves to the PIN screen.
        persistAcrossBackgrounding: true,
      );
    } catch (e) {
      debugPrint('App lock: $e');
      return false;
    }
  }

  /// Turns the lock on or off. Turning it on needs a screen lock on the phone
  /// and a passed check. Returns a message to show when it could not change.
  static Future<String?> setEnabled(bool on) async {
    if (on) {
      if (!await _auth.isDeviceSupported()) {
        return 'Set up a screen lock on this phone first';
      }
      if (!await authenticate()) return 'App lock not turned on';
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, on);
    enabled.value = on;
    return null;
  }
}
