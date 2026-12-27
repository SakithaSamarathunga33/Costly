import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../feedback/tappable.dart';
import 'money_text.dart';

/// "In +Rs 185,000 | Out −Rs 30,590": Home's and Activity's slim row on the
/// sky. Each figure keeps its sign, so it never relies on colour alone.
class InOutRow extends StatelessWidget {
  const InOutRow({
    super.key,
    required this.income,
    required this.expenses,
    required this.currencySymbol,
    required this.onIn,
    required this.onOut,
    this.hidden = false,
    this.period = '',
    this.inSelected,
    this.outSelected,
  });

  final double income;
  final double expenses;
  final String currencySymbol;
  final VoidCallback onIn;
  final VoidCallback onOut;
  final bool hidden;

  /// Read out after the label ("In this month").
  final String period;

  /// Set where a side filters the list (Activity) rather than opening one.
  final bool? inSelected;
  final bool? outSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    Widget side(String label, String sign, double v, Color tone, bool? selected,
        VoidCallback onTap) {
      final amount = hidden
          ? '$currencySymbol ••••'
          : '${v > 0 ? sign : ''}'
              '${AppMoneyFormat.currency(currencySymbol, v, decimalDigits: 0)}';
      return Expanded(
        child: Tappable(
          label: '$label${period.isEmpty ? '' : ' $period'}, '
              '${hidden ? 'hidden' : amount}',
          minSize: 48,
          radius: AppRadius.md,
          selected: selected,
          onTap: onTap,
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    style: AppTypography.bodyMedium.copyWith(
                        fontWeight: selected == true ? FontWeight.w600 : null,
                        color: selected == true
                            ? colors.lavender
                            : colors.textPrimary.withValues(alpha: 0.75))),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(amount,
                      style: AppTypography.moneyStyle(MoneySize.headline)
                          .copyWith(
                              fontSize: 20,
                              color: hidden ? colors.textPrimary : tone)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(children: [
      side('In', '+', income, colors.income, inSelected, onIn),
      Container(
          width: 1,
          height: 40,
          margin: const EdgeInsets.symmetric(horizontal: 16),
          color: colors.borderStrong),
      side('Out', '−', expenses, colors.expense, outSelected, onOut),
    ]);
  }
}
