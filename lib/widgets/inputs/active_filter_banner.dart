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
    final fg = color ?? colors.primary;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          color: color == null ? colors.primaryContainer : color!.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: fg),
            const SizedBox(width: 8),
            Text(label, style: AppTypography.labelMedium.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClear,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(child: Icon(Symbols.close_rounded, size: 17, color: fg)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
