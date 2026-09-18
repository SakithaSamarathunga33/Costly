import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

enum MoneyType { income, expense, neutral }

class MoneyText extends StatelessWidget {
  const MoneyText({
    super.key,
    required this.amount,
    this.type = MoneyType.neutral,
    this.size = MoneySize.body,
    this.showSign = true,
    this.currencySymbol = '\$',
  });

  final double amount;
  final MoneyType type;
  final MoneySize size;
  final bool showSign;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = switch (type) {
      MoneyType.income => colors.income,
      MoneyType.expense => colors.expense,
      MoneyType.neutral => colors.textPrimary,
    };
    final sign = !showSign
        ? ''
        : switch (type) {
            MoneyType.income => '+',
            MoneyType.expense => '−',
            MoneyType.neutral => '',
          };
    final formatted = amount.abs().toStringAsFixed(2);
    return Text(
      '$sign$currencySymbol$formatted',
      style: AppTypography.moneyStyle(size).copyWith(color: color),
    );
  }
}

class AppMoneyFormat {
  AppMoneyFormat._();

  static String compact(double value) {
    final abs = value.abs();
    final sign = value < 0 ? '-' : '';
    if (abs >= 1000000) return '$sign${(abs / 1000000).toStringAsFixed(1)}M';
    if (abs >= 1000) return '$sign${(abs / 1000).toStringAsFixed(1)}K';
    return '$sign${abs.toStringAsFixed(0)}';
  }
}
