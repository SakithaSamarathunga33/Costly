import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'moon_disc.dart';

/// First launch: a full moon rising out of a bank of clouds, once, then
/// still. Transparent around it, so the page's sky shows. Decorative.
class Moonrise extends StatelessWidget {
  const Moonrise({super.key, required this.width});

  final double width;

  static double heightFor(double width) => width * 0.92;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final moon = width * 0.56;
    final page = colors.background;
    Widget clouds(String name, double scale, double bottom, Color color,
            {double shift = 0}) =>
        Positioned(
          left: (width - width * scale) / 2 + width * shift,
          width: width * scale,
          bottom: bottom,
          child: Image.asset('assets/images/home/moon_clouds_$name.webp',
              color: color, colorBlendMode: BlendMode.srcIn),
        );
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: heightFor(width),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // The halo, a circle around the moon's resting place.
            Positioned(
              left: 0,
              top: -width * 0.08,
              width: width,
              height: width,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      for (final a in [0.75, 0.55, 0.0])
                        (colors.isDark ? const Color(0xFF9C84E6) : Colors.white)
                            .withValues(alpha: a),
                    ],
                    stops: const [0, 0.55, 1],
                  ),
                ),
              ),
            ),
            clouds(
                'back',
                1.5,
                width * 0.14,
                (colors.isDark ? const Color(0xFFB7A6E6) : Colors.white)
                    .withValues(alpha: colors.isDark ? 0.4 : 0.8)),
            TweenAnimationBuilder<double>(
              // Waits below while the splash hands over.
              tween: Tween(
                  begin: 1, end: TickerMode.valuesOf(context).enabled ? 0 : 1),
              duration:
                  AppMotion.of(context, const Duration(milliseconds: 1800)),
              curve: AppMotion.entrance,
              builder: (context, v, child) => Positioned(
                left: (width - moon) / 2,
                top: width * 0.14 + v * width * 0.22,
                child: child!,
              ),
              child: MoonDisc(lit: 1, size: moon),
            ),
            // Twice, so the bank is thick enough to hide the moon's foot.
            for (final (scale, bottom, shift) in const [
              (1.5, 0.05, 0.1),
              (1.9, -0.08, -0.25),
            ])
              clouds(
                  'front',
                  scale,
                  width * bottom,
                  colors.isDark
                      ? const Color(0xFF8E78C8)
                      : const Color(0xFFF4F1FF),
                  shift: shift),
            Positioned(
              left: -width,
              right: -width,
              bottom: -width * 0.1,
              height: width * 0.36,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [page.withValues(alpha: 0), page],
                    stops: const [0, 0.9],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
