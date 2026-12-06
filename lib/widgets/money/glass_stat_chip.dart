import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../feedback/tappable.dart';

/// Income or Expenses on the aurora (Home's hero, Activity's): a frosted chip,
/// the figure in its money colour with a sign, so it never relies on colour
/// alone.
class GlassStatChip extends StatelessWidget {
  const GlassStatChip({
    super.key,
    required this.icon,
    required this.label,
    required this.amount,
    required this.tone,
    this.hidden = false,
    this.minWidth = 0,
    this.selected,
    this.onTap,
  });

  final bool hidden;

  /// Set on the card itself: [Tappable] centres its child, so a constraint
  /// from outside would only widen the hit box.
  final double minWidth;

  /// Activity's chips filter the list: true on the chip whose type is
  /// shown (a lavender edge, and "selected" for screen readers). Null where
  /// a chip only navigates (Home).
  final bool? selected;
  final IconData icon;
  final String label;
  final String amount;
  final Color tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tappable(
      // The month follows Activity's month picker, so the label names
      // no month; hidden figures read as "hidden", not as bullets.
      label: '$label, ${hidden ? 'hidden' : amount}',
      radius: AppRadius.md,
      selected: selected,
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minWidth: minWidth),
        padding: const EdgeInsets.fromLTRB(12, 9, 16, 9),
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: colors.isDark ? 0.42 : 0.72),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
              width: selected == true ? 1.5 : 1,
              color: selected == true
                  ? colors.lavender
                  : (colors.isDark ? Colors.white : colors.border)
                      .withValues(alpha: colors.isDark ? 0.10 : 1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: tone),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label,
                      style: AppTypography.bodySmall.copyWith(
                          color: colors.textPrimary.withValues(alpha: 0.75))),
                  // Shrinks rather than cutting a figure short at 2x text.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(amount,
                        maxLines: 1,
                        style: AppTypography.moneyStyle(MoneySize.body)
                            .copyWith(
                                color: tone, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
