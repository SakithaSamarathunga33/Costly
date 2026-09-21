import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Surface card from the design: 1px border + soft shadow.
/// In dark mode, adds a 1px top-edge highlight simulating ambient light.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 24,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final brightness = Theme.of(context).brightness;
    final shape = BorderRadius.circular(radius);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: shape,
        border: brightness == Brightness.dark
            ? Border(
                top: BorderSide(color: colors.glassStroke, width: 1),
                left: BorderSide(color: colors.border, width: 1),
                right: BorderSide(color: colors.border, width: 1),
                bottom: BorderSide(color: colors.border, width: 1),
              )
            : Border.all(color: colors.border),
        boxShadow: AppShadows.card(brightness),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: shape,
        child: InkWell(
          borderRadius: shape,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
