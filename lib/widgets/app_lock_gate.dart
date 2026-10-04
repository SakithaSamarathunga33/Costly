import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../services/app_lock_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'feedback/app_button.dart';

/// Default time the app may sit in the background before it asks again.
const kAppLockGrace = Duration(minutes: 1);

/// Whether a resume after [pausedAt] should lock the app.
bool shouldLock({
  required DateTime? pausedAt,
  required DateTime now,
  Duration grace = kAppLockGrace,
}) =>
    pausedAt != null && now.difference(pausedAt) >= grace;

/// Covers the whole app with a lock screen until [authenticate] passes.
///
/// Sits in `MaterialApp.builder`, above the navigator, so no route can show
/// through. Locks on launch and after [grace] in the background; the
/// system prompt opens by itself each time it locks.
class AppLockGate extends StatefulWidget {
  const AppLockGate({
    super.key,
    required this.enabled,
    required this.child,
    required this.authenticate,
    this.onSignOut,
    this.grace = kAppLockGrace,
    this.now = DateTime.now,
  });

  final bool enabled;
  final Widget child;

  /// Fingerprint / face / device PIN. True when the user passed.
  final Future<bool> Function() authenticate;

  /// Escape hatch when the device check cannot pass (screen lock removed,
  /// broken sensor): signs out and opens the app. The button shows only when
  /// this is set.
  final Future<void> Function()? onSignOut;
  final Duration grace;
  final DateTime Function() now;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  late bool _locked = widget.enabled;
  DateTime? _pausedAt;
  bool _prompting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  @override
  void didUpdateWidget(covariant AppLockGate old) {
    super.didUpdateWidget(old);
    // Turning the lock off in Profile opens the app; turning it on does not
    // lock straight away (the user has just passed the check to enable it).
    if (!widget.enabled && _locked) setState(() => _locked = false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.enabled) return;
    if (state == AppLifecycleState.paused) {
      // A system prompt (here or in Profile) is not leaving the app.
      if (_prompting || AppLock.prompting) return;
      // The device-PIN screen is its own activity and pauses the app too;
      // keep the first time rather than restarting the clock.
      _pausedAt ??= widget.now();
    } else if (state == AppLifecycleState.resumed) {
      final lock = shouldLock(
          pausedAt: _pausedAt, now: widget.now(), grace: widget.grace);
      _pausedAt = null;
      if (lock && !_locked) {
        setState(() => _locked = true);
        _unlock();
      }
    }
  }

  Future<void> _unlock() async {
    if (_prompting || !mounted) return;
    _prompting = true;
    try {
      final ok = await widget.authenticate();
      if (ok && mounted) setState(() => _locked = false);
    } finally {
      _prompting = false;
    }
  }

  Future<void> _signOut() async {
    await widget.onSignOut!();
    if (mounted) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Offstage rather than removed, so app state survives the lock.
        Offstage(offstage: _locked, child: widget.child),
        if (_locked)
          _LockScreen(
              onUnlock: _unlock,
              onSignOut: widget.onSignOut == null ? null : _signOut),
      ],
    );
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({required this.onUnlock, this.onSignOut});

  final VoidCallback onUnlock;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      color: colors.background,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    colors.isDark
                        ? 'assets/images/logo_dark.png'
                        : 'assets/images/logo_light.png',
                    height: 44,
                    semanticLabel: 'Costly',
                  ),
                  const SizedBox(height: 36),
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.primary
                          .withValues(alpha: colors.isDark ? 0.18 : 0.08),
                      border: Border.all(color: colors.border),
                    ),
                    child: Icon(Symbols.lock_rounded,
                        size: 38, color: colors.lavender),
                  ),
                  const SizedBox(height: 20),
                  Text('Costly is locked',
                      textAlign: TextAlign.center,
                      style: AppTypography.screenTitle
                          .copyWith(fontSize: 26, color: colors.textPrimary)),
                  const SizedBox(height: 6),
                  Text('Use your fingerprint, face or screen lock',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMedium
                          .copyWith(color: colors.textSecondary)),
                  const SizedBox(height: 28),
                  AppButton(
                    label: 'Unlock',
                    icon: Symbols.fingerprint_rounded,
                    onPressed: onUnlock,
                  ),
                  if (onSignOut != null) ...[
                    const SizedBox(height: 8),
                    AppButton(
                      label: 'Sign out',
                      variant: AppButtonVariant.text,
                      onPressed: onSignOut,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
