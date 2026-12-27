import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Gradient progress ring (a debt's paid share). The arc tweens to a new value
/// over 500ms rather than snapping, or jumps under reduced motion.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 124,
    this.strokeWidth,
    this.trackColor,
    this.gradient,
    this.child,
    this.semanticLabel,
  });

  /// 0..1. Values above 1 are clamped — the ring never wraps.
  final double value;
  final double size;
  final double? strokeWidth;
  final Color? trackColor;

  /// Two colours, drawn light → deep around the arc. Defaults to the brand ramp.
  final List<Color>? gradient;
  final Widget? child;

  /// Spoken value. Defaults to the percentage, so a ring is never silent.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Stroke scales with the ring: 52 → 4, 124 → 12, 184 → 14, 250 → 16.
    final stroke = strokeWidth ?? (size <= 60 ? 4.0 : size * 0.085);
    final reduced = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: semanticLabel ?? '${(value.clamp(0, 1) * 100).round()} percent',
      excludeSemantics: child == null,
      child: RepaintBoundary(
        child: SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(
                begin: reduced ? value : 0, end: value.clamp(0, 1)),
            duration: AppMotion.of(context, AppMotion.premium),
            curve: AppMotion.standard,
            builder: (context, v, _) => CustomPaint(
              painter: _RingPainter(
                value: v,
                strokeWidth: stroke,
                track: trackColor ?? colors.surfaceVariant,
                gradient:
                    gradient ?? [colors.primaryGradientEnd, colors.primary],
              ),
              child: child == null ? null : Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.strokeWidth,
    required this.track,
    required this.gradient,
  });

  final double value;
  final double strokeWidth;
  final Color track;
  final List<Color> gradient;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = track,
    );

    if (value <= 0) return;

    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * value,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.value != value || old.track != track;
}
