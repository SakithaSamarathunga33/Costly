import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../app_animations.dart';
import '../money/financial_amount.dart';
import '../money/money_text.dart';

/// "Expense added" confirmation: the page behind blurs, a r32 card scales
/// .92 → 1, and a ring then a checkmark draw themselves with a success haptic.
/// The words follow the check in, rising after it starts to draw (Fold's
/// payment check). It dismisses itself after 1.4s: [beforeExit] runs first,
/// so a caller takes its sheet away under the card (the sheet never shows
/// again behind the fading card), then the card fades out.
Future<void> showSuccessOverlay(
  BuildContext context, {
  required String message,
  required double amount,
  required String currencySymbol,
  String? caption,
  VoidCallback? beforeExit,
}) async {
  unawaited(HapticFeedback.mediumImpact());
  final navigator = Navigator.of(context, rootNavigator: true);
  // Holding the route means the dismissal removes *this* overlay, never
  // whatever happens to be on top after 1.4s.
  final route = PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: AppMotion.fast,
    // Back waits for the card: dismissing it early showed the sheet with a
    // busy Save, and a second back then lost the saved result.
    pageBuilder: (_, __, ___) => PopScope(
      canPop: false,
      child: _SuccessOverlay(
        message: message,
        amount: amount,
        currencySymbol: currencySymbol,
        caption: caption,
      ),
    ),
    transitionsBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
  );
  // A screen reader needs time to read the card out.
  final dwell = MediaQuery.accessibleNavigationOf(context)
      ? const Duration(seconds: 4)
      : const Duration(milliseconds: 1400);
  final shown = navigator.push(route);
  await Future<void>.delayed(dwell);
  try {
    beforeExit?.call();
  } finally {
    // Never left blocking the app, whatever the caller did.
    if (route.isCurrent) {
      navigator.pop();
    } else if (route.isActive) {
      navigator.removeRoute(route);
    }
  }
  await shown;
}

class _SuccessOverlay extends StatefulWidget {
  const _SuccessOverlay({
    required this.message,
    required this.amount,
    required this.currencySymbol,
    this.caption,
  });

  final String message;
  final double amount;
  final String currencySymbol;
  final String? caption;

  @override
  State<_SuccessOverlay> createState() => _SuccessOverlayState();
}

class _SuccessOverlayState extends State<_SuccessOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: AppMotion.premium,
  )..forward();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// The [i]th line under the check: in once the check starts to draw
  /// (half of [AppMotion.premium]), each a beat after the one above.
  static Widget _follow(int i, Widget child) => FadeSlideIn(
        delay: Duration(milliseconds: 220 + 40 * i),
        duration: AppMotion.normal,
        beginSlideY: 0.35,
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) _ctrl.value = 1;

    // One stable label: the words fade in a beat late, and a live region
    // whose merged label grew would be read out again.
    return Semantics(
      liveRegion: true,
      excludeSemantics: true,
      label: [
        widget.message,
        MoneyText.spoken(
            MoneyType.neutral, widget.amount, widget.currencySymbol),
        if (widget.caption != null) widget.caption!,
      ].join(', '),
      // A route of its own with no Material under it: without this the text
      // falls back to the yellow-underlined error style.
      child: Material(
        type: MaterialType.transparency,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            color: colors.background.withValues(alpha: 0.55),
            alignment: Alignment.center,
            child: ScaleTransition(
              scale: Tween<double>(begin: reduced ? 1 : 0.92, end: 1).animate(
                CurvedAnimation(parent: _ctrl, curve: AppMotion.entrance),
              ),
              child: Container(
                width: 280,
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 28),
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(AppRadius.sheet),
                  border: Border.all(color: colors.glassStroke),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 80,
                      spreadRadius: -30,
                      offset: const Offset(0, 40),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 84,
                      height: 84,
                      child: AnimatedBuilder(
                        animation: _ctrl,
                        builder: (context, _) => CustomPaint(
                          painter: _RingCheckPainter(
                            progress: _ctrl.value,
                            ring: colors.primary,
                            check: colors.textPrimary,
                            glow: colors.primary.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _follow(
                      0,
                      Text(
                        widget.message,
                        style: AppTypography.bodyLarge.copyWith(
                            fontWeight: FontWeight.w400,
                            color: colors.textSecondary),
                      ),
                    ),
                    const SizedBox(height: 6),
                    _follow(
                      1,
                      FinancialAmount(
                        amount: widget.amount,
                        currency: widget.currencySymbol,
                        size: FinancialAmountSize.ring,
                        alignment: MainAxisAlignment.center,
                      ),
                    ),
                    if (widget.caption != null) ...[
                      const SizedBox(height: 10),
                      _follow(
                          2,
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: colors.surfaceVariant,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.full),
                            ),
                            child: Text(
                              widget.caption!,
                              style: AppTypography.labelMedium
                                  .copyWith(color: colors.textPrimary),
                            ),
                          )),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingCheckPainter extends CustomPainter {
  _RingCheckPainter({
    required this.progress,
    required this.ring,
    required this.check,
    required this.glow,
  });

  final double progress;
  final Color ring;
  final Color check;
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 4;

    canvas.drawCircle(
      center,
      radius + 16,
      Paint()
        ..shader = RadialGradient(
          colors: [glow, glow.withValues(alpha: 0)],
          stops: const [0, 0.7],
        ).createShader(Rect.fromCircle(center: center, radius: radius + 16)),
    );

    // Ring draws over the first 60%, then the check strokes in.
    final ringT = (progress / 0.6).clamp(0.0, 1.0);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * ringT,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = ring,
    );

    final checkT = ((progress - 0.5) / 0.5).clamp(0.0, 1.0);
    if (checkT <= 0) return;
    final s = size.width / 84;
    final path = Path()
      ..moveTo(27 * s, 43 * s)
      ..lineTo(37.5 * s, 53 * s)
      ..lineTo(57.5 * s, 32 * s);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = check;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * checkT), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingCheckPainter old) =>
      old.progress != progress;
}
