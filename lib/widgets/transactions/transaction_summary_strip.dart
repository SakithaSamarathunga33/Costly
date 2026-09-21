import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../money/money_text.dart';

/// Income / Expenses / Net for the transactions currently on screen (respects
/// the active filters), with a count. Colour is never the only cue: each cell
/// has a text label and the amounts carry +/− signs.
class TransactionSummaryStrip extends StatelessWidget {
  const TransactionSummaryStrip({
    super.key,
    required this.income,
    required this.expense,
    required this.count,
    this.currencySymbol = '\$',
  });

  final double income;
  final double expense;
  final int count;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final net = income - expense;
    final netType = net == 0 ? MoneyType.neutral : (net > 0 ? MoneyType.income : MoneyType.expense);

    Widget cell(String label, double amount, MoneyType type) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppTypography.bodySmall.copyWith(color: colors.textSecondary)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: MoneyText(amount: amount, type: type, size: MoneySize.body, currencySymbol: currencySymbol),
              ),
            ],
          ),
        );

    Widget divider() => Container(
          width: 1,
          height: 34,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          color: colors.border,
        );

    return Semantics(
      container: true,
      label: '$count transactions. '
          'Income ${MoneyText.spoken(MoneyType.neutral, income, currencySymbol)}, '
          'expenses ${MoneyText.spoken(MoneyType.neutral, expense, currencySymbol)}, '
          'net ${MoneyText.spoken(MoneyType.neutral, net.abs(), currencySymbol)}${net < 0 ? ' negative' : ''}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md + 4),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            cell('Income', income, MoneyType.income),
            divider(),
            cell('Expenses', expense, MoneyType.expense),
            divider(),
            cell('Net', net.abs(), netType),
          ],
        ),
      ),
    );
  }
}
