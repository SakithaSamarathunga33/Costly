import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Budget colour ramp: brand purple under 80%, gold from 80%, red at 100%.
Color budgetColor(AppColors colors, double ratio) => colors.budgetTone(ratio);

/// Rounded track + fill. The fill grows 0 → value on first paint and tweens its
/// colour across the 80% / 100% thresholds over 350ms, so a budget crossing a
/// line shades over instead of flashing.
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({
    super.key,
    required this.value,
    required this.color,
    this.height = 8,
    this.gradient,
    this.trackColor,
  });

  final double value;
  final Color color;
  final double height;

  /// Used instead of [color] for the under-80% brand ramp.
  final LinearGradient? gradient;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(height / 2);
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        height: height,
        color: trackColor ?? colors.surfaceVariant,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: value.clamp(0.0, 1.0)),
          duration: AppMotion.of(context, AppMotion.cinematic),
          curve: AppMotion.standard,
          // heightFactor 1: the fill has no child, so with the track's loose
          // height it would collapse to 0px and never show.
          builder: (context, v, _) => FractionallySizedBox(
            widthFactor: v,
            heightFactor: 1,
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: color),
              duration: AppMotion.of(context, AppMotion.smooth),
              builder: (context, tone, _) => DecoratedBox(
                decoration: BoxDecoration(
                  color: gradient == null ? (tone ?? color) : null,
                  gradient: gradient,
                  borderRadius: radius,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
