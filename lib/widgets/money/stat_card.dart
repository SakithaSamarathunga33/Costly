import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../layout/app_card.dart';
import 'money_text.dart';

/// Design stat card: r20 bordered card — icon, uppercase label, amount, trend line.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.amount,
    this.type = MoneyType.neutral,
    this.currencySymbol = '\$',
    this.trendText,
    this.trendColor,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final double amount;
  final MoneyType type;
  final String currencySymbol;
  final String? trendText;
  final Color? trendColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = type == MoneyType.income
        ? colors.income
        : type == MoneyType.expense
            ? colors.expense
            : colors.primary;

    return AppCard(
      radius: 20,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: accent, size: 20),
            const SizedBox(height: 8),
            Text(label.toUpperCase(), style: AppTypography.labelSmall.copyWith(color: colors.textSecondary, letterSpacing: 0.6)),
            const SizedBox(height: 8),
            MoneyText(amount: amount, size: MoneySize.title, currencySymbol: currencySymbol, showSign: false),
            if (trendText != null) ...[
              const SizedBox(height: 8),
              Text(
                trendText!,
                style: AppTypography.labelSmall.copyWith(
                  letterSpacing: 0,
                  fontWeight: FontWeight.w600,
                  color: trendColor ?? colors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
