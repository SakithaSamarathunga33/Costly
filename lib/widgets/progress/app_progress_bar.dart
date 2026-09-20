import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Budget colour ramp from the design: primary → warning at 80% → danger at 100%.
Color budgetColor(AppColors colors, double ratio) =>
    ratio >= 1 ? colors.danger : (ratio >= 0.8 ? colors.warning : colors.primary);

/// Rounded track + fill (sunken track, r999).
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({super.key, required this.value, required this.color, this.height = 8});

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: height,
        color: colors.surfaceVariant,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value.clamp(0.0, 1.0),
          child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999))),
        ),
      ),
    );
  }
}
