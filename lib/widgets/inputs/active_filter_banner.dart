import '../feedback/tappable.dart';
import '../../theme/app_spacing.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Design active-filter pill: tinted primary container, icon · label · close.
class ActiveFilterBanner extends StatelessWidget {
  const ActiveFilterBanner({
    super.key,
    required this.label,
    required this.onClear,
    this.icon = Symbols.sell_rounded,
    this.color,
  });

  final String label;
  final VoidCallback onClear;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fg = color ?? colors.lavender;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          // Untinted: the brand container, where lavender text is 5.35:1
          // (a 22% primary wash over the background was 4.3:1).
          color: color?.withValues(alpha: 0.22) ?? colors.primaryContainer,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color: (color ?? colors.primary).withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: fg),
            const SizedBox(width: 8),
            Text(label,
                style: AppTypography.labelMedium.copyWith(
                    fontSize: 13, fontWeight: FontWeight.w600, color: fg)),
            Tappable(
              label: 'Clear filter',
              minSize: 44,
              radius: AppRadius.full,
              onTap: onClear,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                    child: Icon(Symbols.close_rounded, size: 17, color: fg)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
