import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'app_button.dart';

/// Design empty state: 84px sunken circle, 17/700 title, muted subtitle, tinted pill action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: 56),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: colors.surfaceVariant, shape: BoxShape.circle),
            child: Icon(icon, color: colors.textDisabled, size: 38),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(title, textAlign: TextAlign.center, style: AppTypography.titleLarge.copyWith(fontSize: 17, color: colors.textPrimary)),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(subtitle!, textAlign: TextAlign.center, style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.lg),
            PillButton(
              label: actionLabel!,
              onPressed: onAction,
              fontSize: 14,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ],
        ],
      ),
    );
  }
}
