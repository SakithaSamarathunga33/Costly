import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class ActiveFilterBanner extends StatelessWidget {
  const ActiveFilterBanner({
    super.key,
    required this.label,
    required this.onClear,
    this.icon = Icons.label_outline,
    this.color,
  });

  final String label;
  final VoidCallback onClear;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.colors.primary;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.only(left: AppSpacing.md),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: tint.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: tint),
            const SizedBox(width: AppSpacing.xs),
            Text(label, style: AppTypography.labelMedium.copyWith(color: tint)),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClear,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(child: Icon(Icons.close, size: 16, color: tint)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
