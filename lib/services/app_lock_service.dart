import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app-lock setting and the system check behind it.
///
/// Off by default. Unlocking accepts fingerprint, face or the phone's own
/// screen lock, so a phone without biometrics still works.
class AppLock {
  AppLock._();

  static const _key = 'app_lock_enabled';
  static const _graceKey = 'app_lock_grace_seconds';
  static final _auth = LocalAuthentication();

  /// `MainActivity` sets FLAG_SECURE through this, which keeps the app out of
  /// the Recents thumbnail and screenshots while the lock is on.
  static const _secure = MethodChannel('costly/secure');

  /// Drives `AppLockGate` in `main.dart`.
  static final enabled = ValueNotifier<bool>(false);

  /// How long the app may sit in the background before it locks again.
  static final grace = ValueNotifier<Duration>(const Duration(minutes: 1));

  /// The choices offered in Profile.
  static const graceOptions = [
    Duration.zero,
    Duration(minutes: 1),
    Duration(minutes: 5),
  ];

  /// True while the system prompt is up. The device-PIN screen pauses the
  /// app, and that pause must not count as leaving it.
  static bool prompting = false;

  /// Whether the phone has a screen lock or biometrics to pass. Swapped in
  /// tests.
  @visibleForTesting
  static Future<bool> Function() deviceSupported = defaultDeviceSupported;
  static Future<bool> defaultDeviceSupported() => _auth.isDeviceSupported();

  /// The stored setting could not be read. Lock, unless the phone has nothing
  /// that could unlock it (the lock can only have been turned on with one).
  static Future<void> failClosed() async {
    enabled.value = true;
    try {
      if (!await deviceSupported()) enabled.value = false;
    } catch (e) {
      debugPrint('App lock support check: $e');
    }
    await _syncSecure();
  }

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    enabled.value = prefs.getBool(_key) ?? false;
    grace.value = Duration(seconds: prefs.getInt(_graceKey) ?? 60);
    // The phone's screen lock was removed since the lock was turned on: the
    // prompt could never pass, so the app would be shut for good. Switch the
    // lock off rather than trap the owner out of their own data.
    if (enabled.value) {
      try {
        if (!await deviceSupported()) {
          enabled.value = false;
          await prefs.setBool(_key, false);
        }
      } catch (e) {
        debugPrint('App lock support check: $e');
      }
    }
    await _syncSecure();
  }

  /// Shows the system prompt. False on cancel, failure or no support.
  static Future<bool> authenticate({String reason = 'Unlock Costly'}) async {
    prompting = true;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        // Keeps the prompt alive if the user briefly leaves to the PIN screen.
        persistAcrossBackgrounding: true,
      );
    } catch (e) {
      debugPrint('App lock: $e');
      return false;
    } finally {
      prompting = false;
    }
  }

  /// Turns the lock on or off. Either way needs a passed check, so someone
  /// holding an unlocked phone cannot switch it off. Returns a message to
  /// show when it could not change.
  static Future<String?> setEnabled(bool on) async {
    if (on && !await _auth.isDeviceSupported()) {
      return 'Set up a screen lock on this phone first';
    }
    if (!await authenticate(
        reason: on ? 'Turn on app lock' : 'Turn off app lock')) {
      return on ? 'App lock not turned on' : 'App lock left on';
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, on);
    enabled.value = on;
    await _syncSecure();
    return null;
  }

  static Future<void> setGrace(Duration d) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_graceKey, d.inSeconds);
    grace.value = d;
  }

  static Future<void> _syncSecure() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _secure.invokeMethod('set', enabled.value);
    } on MissingPluginException {
      // Tests and the preview harness have no native side.
    } catch (e) {
      debugPrint('FLAG_SECURE: $e');
    }
  }
}
