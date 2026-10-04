import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../money/money_text.dart';

/// Activity's summary card: an optional [header] row (the month pills), then
/// Total Income and Total Expenses side by side for whatever is on screen.
/// Each figure carries an arrow and a word, so it reads without colour.
class TransactionSummaryStrip extends StatelessWidget {
  const TransactionSummaryStrip({
    super.key,
    required this.income,
    required this.expense,
    required this.count,
    this.header,
    this.currencySymbol = '\$',
  });

  final double income;
  final double expense;
  final int count;
  final Widget? header;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    Widget figure(String label, double amount, Color tone, IconData icon,
            Color amountColor) =>
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tone.withValues(alpha: colors.isDark ? 0.18 : 0.12),
              ),
              child: Icon(icon, size: 20, color: tone),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      AppMoneyFormat.currency(currencySymbol, amount,
                          decimalDigits: 0),
                      style: AppTypography.moneyStyle(MoneySize.headline)
                          .copyWith(fontSize: 20, color: amountColor),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
            colors.primary.withValues(alpha: colors.isDark ? 0.10 : 0.05),
            colors.surface),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) ...[header!, const SizedBox(height: 14)],
          Semantics(
            container: true,
            label: '$count transactions. '
                'Total income ${MoneyText.spoken(MoneyType.neutral, income, currencySymbol)}, '
                'total expenses ${MoneyText.spoken(MoneyType.neutral, expense, currencySymbol)}',
            excludeSemantics: true,
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: figure('Total Income', income, colors.income,
                        Symbols.arrow_upward_rounded, colors.income),
                  ),
                  VerticalDivider(
                      width: 20, thickness: 1, color: colors.border),
                  Expanded(
                    child: figure('Total Expenses', expense, colors.expense,
                        Symbols.arrow_downward_rounded, colors.textPrimary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
