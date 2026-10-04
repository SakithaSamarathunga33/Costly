import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// The Costly mark: an open C drawn in the brand gradient with a rising gold
/// line through it. No currency glyph — the shape carries the brand.
///
/// [tile] wraps it in the rounded card the splash and auth screens use.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 84,
    this.tile = true,
    this.glow = false,
  });

  final double size;
  final bool tile;

  /// Purple bloom behind the tile (splash only).
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final glyph = CustomPaint(
      size: Size.square(size * (tile ? 0.62 : 1)),
      painter: _MarkPainter(
        arcStart: colors.primary,
        arcEnd: colors.isDark ? colors.lavender : colors.primaryGradientEnd,
        tick: colors.gold,
      ),
    );
    if (!tile) return glyph;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(size * 0.31),
        border: Border.all(color: colors.textPrimary.withValues(alpha: 0.10)),
        boxShadow: glow
            ? [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.7),
                  blurRadius: 60,
                  spreadRadius: -20,
                  offset: const Offset(0, 30),
                ),
              ]
            : AppShadows.card(colors),
      ),
      child: glyph,
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({
    required this.arcStart,
    required this.arcEnd,
    required this.tick,
  });

  final Color arcStart;
  final Color arcEnd;
  final Color tick;

  @override
  void paint(Canvas canvas, Size size) {
    // Geometry is authored on the design's 64x64 grid and scaled from there.
    final k = size.width / 64;
    final rect =
        Rect.fromCircle(center: Offset(32 * k, 32 * k), radius: 22 * k);

    canvas.drawArc(
      rect,
      -math.pi / 4.35,
      -math.pi * 1.5,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6 * k
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [arcStart, arcEnd],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ).createShader(rect),
    );

    final path = Path()
      ..moveTo(21 * k, 40 * k)
      ..lineTo(28.5 * k, 32.5 * k)
      ..lineTo(34 * k, 37 * k)
      ..lineTo(45 * k, 26 * k);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5 * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = tick,
    );
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) =>
      old.arcStart != arcStart || old.arcEnd != arcEnd || old.tick != tick;
}
