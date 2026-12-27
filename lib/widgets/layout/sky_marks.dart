import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// What the Debts and Recurring headers hold in their sky (`AppScaffold.sky`).
/// Decorative: the text beside them says the same.

Color _glow(AppColors c) =>
    c.isDark ? const Color(0xFFD9C9FF) : const Color(0xFFFFFFFF);

/// Bright enough on the pale morning sky, where white is hard to see.
Color _bright(AppColors c) => c.isDark ? Colors.white : c.primary;

/// A debt as an eclipse that passes: the bright part of the thin ring is
/// exactly the share already [paid] (0-1).
class EclipseRing extends StatelessWidget {
  const EclipseRing({super.key, required this.paid});

  final double paid;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 18, right: 28),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: paid.clamp(0.0, 1.0)),
            duration: AppMotion.of(context, AppMotion.cinematic),
            curve: AppMotion.morph,
            builder: (context, v, _) => CustomPaint(
              size: const Size.square(104),
              painter: _EclipsePainter(v, context.colors),
            ),
          ),
        ),
      );
}

class _EclipsePainter extends CustomPainter {
  _EclipsePainter(this.paid, this.colors);

  final double paid;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = (Offset.zero & size).deflate(3);
    Paint stroke(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;
    canvas.drawOval(
        ring,
        stroke(
            1.5, _bright(colors).withValues(alpha: colors.isDark ? 0.3 : 0.4)));
    if (paid <= 0) return;
    void arc(Paint paint) =>
        canvas.drawArc(ring, -math.pi / 2, 2 * math.pi * paid, false, paint);
    arc(stroke(16, _glow(colors).withValues(alpha: 0.55))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    arc(stroke(4, _bright(colors)));
  }

  @override
  bool shouldRepaint(_EclipsePainter old) =>
      old.paid != paid || old.colors != colors;
}

/// Payments in orbit: one star per payment ([count]) along a thin ellipse,
/// the next one brighter with its date ([label]).
class PaymentOrbit extends StatelessWidget {
  const PaymentOrbit({super.key, required this.count, required this.label});

  final int count;
  final String label;

  /// Room the orbit needs between the back button and the title.
  static const double height = 76;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.infinite,
        painter: _OrbitPainter(
          count: math.min(count, 10),
          label: label,
          colors: context.colors,
          top: MediaQuery.paddingOf(context).top,
          scaler: MediaQuery.textScalerOf(context),
        ),
      );
}

class _OrbitPainter extends CustomPainter {
  _OrbitPainter({
    required this.count,
    required this.label,
    required this.colors,
    required this.top,
    required this.scaler,
  });

  final int count;
  final String label;
  final AppColors colors;
  final double top;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.6, top + 84);
    final radius = Size(size.width * 0.43, 40);
    final ink = _bright(colors);
    Offset at(double angle) =>
        center +
        Offset(math.cos(angle) * radius.width, math.sin(angle) * radius.height);

    final oval = Rect.fromCenter(
        center: center, width: radius.width * 2, height: radius.height * 2);
    canvas.drawOval(
        oval,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          // Fades out towards the title below it.
          ..shader = LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [ink.withValues(alpha: 0.7), ink.withValues(alpha: 0)],
          ).createShader(oval));
    if (count == 0) return;

    // The next one upper right, the rest after it back along the top.
    const first = -math.pi * 0.3;
    for (var i = count - 1; i >= 0; i--) {
      final p = at(first - i * math.min(0.5, math.pi * 1.1 / count));
      final next = i == 0;
      canvas.drawCircle(
          p,
          next ? 13 : 6,
          Paint()
            ..color = (next && colors.isDark ? _glow(colors) : ink)
                .withValues(alpha: next ? 0.6 : 0.35)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, next ? 8 : 3));
      canvas.drawCircle(p, next ? 6 : 3, Paint()..color = ink);
    }
    final text = TextPainter(
      text: TextSpan(
          text: label,
          style: AppTypography.labelMedium.copyWith(color: colors.textPrimary)),
      textDirection: TextDirection.ltr,
      textScaler: scaler.clamp(maxScaleFactor: 1.4),
    )..layout();
    final star = at(first);
    text.paint(
        canvas,
        Offset(
            (star.dx - text.width / 2).clamp(
                0, math.max(0, size.width - text.width - AppSpacing.gutter)),
            star.dy - 16 - text.height));
    text.dispose();
  }

  @override
  bool shouldRepaint(_OrbitPainter old) =>
      old.count != count ||
      old.label != label ||
      old.colors != colors ||
      old.top != top ||
      old.scaler != scaler;
}
