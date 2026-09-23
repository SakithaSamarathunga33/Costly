import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Surface card: r22, 1px border, and — in light mode only — a lavender-tinted
/// shadow. Midnight separates surfaces with the border and a tonal step, never
/// a shadow.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = AppRadius.lg,
    this.onTap,
    this.borderColor,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  /// Highlights a card (e.g. the expanded category) with a purple-tinted edge.
  final Color? borderColor;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = BorderRadius.circular(radius);
    return Container(
      decoration: BoxDecoration(
        color: color ?? colors.surface,
        borderRadius: shape,
        border: Border.all(color: borderColor ?? colors.border),
        boxShadow: AppShadows.card(colors),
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
