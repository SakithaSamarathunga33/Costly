import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';

class BalanceHeroCard extends StatelessWidget {
  const BalanceHeroCard({
    super.key,
    required this.balance,
    required this.income,
    required this.expense,
    this.monthLabel,
    this.currencySymbol = '\$',
    this.onPrevMonth,
    this.onNextMonth,
  });

  final double balance;
  final double income;
  final double expense;
  final String? monthLabel;
  final String currencySymbol;
  final VoidCallback? onPrevMonth;
  final VoidCallback? onNextMonth;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, AppSpacing.xxl, AppSpacing.xxl, AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors.brandGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: AppShadows.floating(Theme.of(context).brightness),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (onPrevMonth != null)
                IconButton(
                  onPressed: onPrevMonth,
                  icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
                ),
              Expanded(
                child: Text(
                  monthLabel ?? 'Balance this month',
                  textAlign: onPrevMonth != null ? TextAlign.center : TextAlign.start,
                  style: AppTypography.bodyMedium.copyWith(color: Colors.white.withValues(alpha: 0.8)),
                ),
              ),
              if (onNextMonth != null)
                IconButton(
                  onPressed: onNextMonth,
                  icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            NumberFormat.currency(symbol: '$currencySymbol ', decimalDigits: 2).format(balance),
            style: AppTypography.displayMoney.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              _chip(Icons.arrow_upward_rounded, MoneyText(amount: income, type: MoneyType.income, currencySymbol: currencySymbol, size: MoneySize.body, colorOverride: Colors.white)),
              const SizedBox(width: AppSpacing.sm),
              _chip(Icons.arrow_downward_rounded, MoneyText(amount: expense, type: MoneyType.expense, currencySymbol: currencySymbol, size: MoneySize.body, colorOverride: Colors.white)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, Widget money) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 4),
          money,
        ],
      ),
    );
  }
}
