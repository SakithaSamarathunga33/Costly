import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// 44px squircle holding a filled category glyph, washed in the category
/// tone at 15%. No border — the tint alone separates it from the card.
///
/// The tone is stored at its Midnight value, so the light theme darkens it
/// here rather than every call site doing it.
class CategoryIcon extends StatelessWidget {
  const CategoryIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
    this.logoAsset,
  });

  final IconData icon;
  final Color color;
  final double size;

  /// A brand mark (pay-later providers) shown full-bleed instead of [icon].
  final String? logoAsset;

  @override
  Widget build(BuildContext context) {
    // Radius tracks the box so 32 / 40 / 44 / 52 all read as the same shape.
    final radius = size * 0.318;
    if (logoAsset != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(logoAsset!,
            width: size, height: size, fit: BoxFit.cover),
      );
    }
    final colors = context.colors;
    final tone = colors.categoryTone(color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: colors.isDark ? 0.15 : 0.16),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(icon, fill: 1, color: tone, size: size * 0.455),
    );
  }
}
