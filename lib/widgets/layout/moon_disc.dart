import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'moon_sky.dart';

/// A still moon lit by [lit] (0-1): a budget's share left, or with [waxing]
/// a goal's progress, lit from the other side as the real one is. More light
/// is always better.
///
/// Small ones are plain shapes; from 36px it is Home's own moon
/// (`shaders/moon.frag`), with a glow when [glow] is set. Decorative: the
/// figure beside it says the same.
class MoonDisc extends StatefulWidget {
  const MoonDisc({
    super.key,
    required this.lit,
    required this.size,
    this.waxing = false,
    this.glow = false,
    this.tone,
    this.onPage = false,
  });

  final double lit;
  final double size;
  final bool waxing;
  final bool glow;

  /// Colour of the lit part of a small one (gold near a limit).
  final Color? tone;

  /// On the page rather than in the sky.
  final bool onPage;

  @override
  State<MoonDisc> createState() => _MoonDiscState();
}

class _MoonDiscState extends State<MoonDisc> {
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    if (widget.size < 36) return;
    _shader = MoonSky.shader();
    if (_shader != null) return;
    MoonSky.preload().then((_) {
      if (mounted) setState(() => _shader = MoonSky.shader());
    });
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lit = widget.lit.isFinite ? widget.lit.clamp(0.0, 1.0) : 0.0;
    return ExcludeSemantics(
      child: Transform.flip(
        flipX: widget.waxing,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: lit, end: lit),
          duration: AppMotion.of(context, AppMotion.premium),
          curve: AppMotion.morph,
          builder: (context, lit, _) => CustomPaint(
            size: Size.square(widget.size),
            painter: _DiscPainter(
              lit: lit,
              colors: context.colors,
              shader: _shader,
              glow: widget.glow,
              tone: widget.tone,
              onPage: widget.onPage,
            ),
          ),
        ),
      ),
    );
  }
}

class _DiscPainter extends CustomPainter {
  _DiscPainter({
    required this.lit,
    required this.colors,
    required this.shader,
    required this.glow,
    required this.tone,
    required this.onPage,
  });

  final bool onPage;
  final double lit;
  final AppColors colors;
  final ui.FragmentShader? shader;
  final bool glow;
  final Color? tone;

  @override
  void paint(Canvas canvas, Size size) {
    final disc = Offset.zero & size;
    if (glow) MoonSky.paintGlow(canvas, disc, lit, colors);
    final shader = this.shader;
    if (shader != null) {
      MoonSky.paintMoon(canvas, disc, shader, lit, 0.12, colors,
          onPage: onPage);
      return;
    }
    canvas.drawOval(
        disc,
        Paint()
          ..color = colors.isDark
              ? const Color(0xFF3A2D66)
              : const Color(0xFFBDB6DE));
    if (lit <= 0) return;
    // Left half, plus or minus the terminator's half ellipse.
    final k = 2 * lit - 1;
    final path = Path()
      ..moveTo(disc.center.dx, disc.top)
      ..arcTo(disc, -math.pi / 2, -math.pi, false)
      ..arcTo(
          Rect.fromCenter(
              center: disc.center,
              width: math.max(disc.width * k.abs(), 0.01),
              height: disc.height),
          math.pi / 2,
          k >= 0 ? -math.pi : math.pi,
          false)
      ..close();
    canvas.drawPath(
        path,
        Paint()
          ..color = tone ??
              (colors.isDark ? const Color(0xFFE4DAFF) : colors.primary));
  }

  @override
  bool shouldRepaint(_DiscPainter old) =>
      old.lit != lit ||
      old.colors != colors ||
      old.shader != shader ||
      old.tone != tone ||
      old.glow != glow ||
      old.onPage != onPage;
}
