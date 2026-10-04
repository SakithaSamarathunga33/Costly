import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../money/money_text.dart';

/// One muted line under the type toggle: the period, then money in and money
/// out for whatever is on screen. Each figure carries its own sign and label,
/// so the row reads without colour.
class TransactionSummaryStrip extends StatelessWidget {
  const TransactionSummaryStrip({
    super.key,
    required this.income,
    required this.expense,
    required this.count,
    this.periodLabel,
    this.currencySymbol = '\$',
  });

  final double income;
  final double expense;
  final int count;
  final String? periodLabel;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final muted = AppTypography.bodySmall.copyWith(color: colors.textSecondary);

    Widget figure(String label, String sign, double amount, Color tone) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: muted),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '$sign ${AppMoneyFormat.currency(currencySymbol, amount, decimalDigits: 0)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.moneyStyle(MoneySize.body)
                    .copyWith(fontSize: 13, color: tone),
              ),
            ),
          ],
        );

    return Semantics(
      container: true,
      label: '$count transactions. '
          'In ${MoneyText.spoken(MoneyType.neutral, income, currencySymbol)}, '
          'out ${MoneyText.spoken(MoneyType.neutral, expense, currencySymbol)}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        // Wraps to a second line at large text sizes instead of overflowing.
        child: Wrap(
          spacing: 18,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (periodLabel != null) Text(periodLabel!, style: muted),
            figure('In', '+', income, colors.income),
            figure('Out', '−', expense, colors.textPrimary),
          ],
        ),
      ),
    );
  }
}
