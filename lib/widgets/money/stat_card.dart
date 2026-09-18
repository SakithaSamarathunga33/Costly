import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.amount,
    this.type = MoneyType.neutral,
    this.currencySymbol = '\$',
    this.trendText,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final double amount;
  final MoneyType type;
  final String currencySymbol;
  final String? trendText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = type == MoneyType.income
        ? colors.income
        : type == MoneyType.expense
            ? colors.expense
            : colors.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppShadows.card(Theme.of(context).brightness),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: accent, size: 14),
                const SizedBox(width: AppSpacing.xs),
                Text(label, style: AppTypography.labelSmall.copyWith(color: accent)),
                const Spacer(),
                if (onTap != null) Icon(Icons.chevron_right, color: accent.withValues(alpha: 0.5), size: 16),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            MoneyText(amount: amount, type: type, size: MoneySize.title, currencySymbol: currencySymbol),
            if (trendText != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(trendText!, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
            ],
          ],
        ),
      ),
    );
  }
}
