import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

enum MoneyType { income, expense, transfer, neutral }

class MoneyText extends StatelessWidget {
  const MoneyText({
    super.key,
    required this.amount,
    this.type = MoneyType.neutral,
    this.size = MoneySize.body,
    this.showSign = true,
    this.currencySymbol = '\$',
    this.colorOverride,
  });

  final double amount;
  final MoneyType type;
  final MoneySize size;
  final bool showSign;
  final String currencySymbol;
  final Color? colorOverride;

  /// Screen-reader wording; the +/− glyphs alone are read inconsistently.
  static String spoken(MoneyType type, double amount, String symbol) {
    final kind = switch (type) {
      MoneyType.income => 'income ',
      MoneyType.expense => 'expense ',
      MoneyType.transfer => 'transfer ',
      MoneyType.neutral => '',
    };
    return '$kind${AppMoneyFormat.currency(symbol, amount.abs())}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = colorOverride ??
        switch (type) {
          MoneyType.income => colors.income,
          MoneyType.expense => colors.expense,
          MoneyType.transfer => colors.textPrimary,
          MoneyType.neutral => colors.textPrimary,
        };
    // The sign carries the meaning on its own, so it is always spaced off the
    // figure rather than glued to it ("− LKR 2,350").
    final sign = !showSign
        ? ''
        : switch (type) {
            MoneyType.income => '+ ',
            MoneyType.expense => '− ',
            MoneyType.transfer => '',
            MoneyType.neutral => '',
          };
    final formatted = AppMoneyFormat.currency(currencySymbol, amount.abs());
    return Text(
      '$sign$formatted',
      maxLines: 1,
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

  // A NumberFormat parses its pattern on construction, and a list of rows
  // asked for one per figure: keep one per (symbol, digits).
  static final _formats = <(String, int), NumberFormat>{};

  /// Whole amounts render without decimals ("Rs 1,850"), fractional ones with two.
  static String currency(String symbol, double value, {int? decimalDigits}) {
    final digits = decimalDigits ?? (value == value.roundToDouble() ? 0 : 2);
    return (_formats[(symbol, digits)] ??= NumberFormat.currency(
      symbol: '$symbol ',
      decimalDigits: digits,
    ))
        .format(value);
  }

  static final _grouped = NumberFormat('#,##0');

  /// A whole number with thousands separators ("1,234,567").
  static String grouped(int value) => _grouped.format(value);
}
