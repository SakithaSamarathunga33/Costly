import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';

/// Day header above a day's rows: the label in sentence case on the
/// left ("Today", "Thursday, 3 December"), the day's signed net on the right.
class DateGroupHeader extends StatelessWidget {
  const DateGroupHeader({
    super.key,
    required this.date,
    required this.net,
    this.currencySymbol = '\$',
    this.useRelativeLabels = true,
  });

  final DateTime date;
  final double net;
  final String currencySymbol;
  final bool useRelativeLabels;

  String get label {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (useRelativeLabels && day == today) return 'Today';
    if (useRelativeLabels && day == today.subtract(const Duration(days: 1))) {
      return 'Yesterday';
    }
    return DateFormat('EEEE, d MMMM').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final sign = net > 0 ? '+ ' : (net < 0 ? '− ' : '');
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 4),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleMedium
                    .copyWith(color: colors.textPrimary),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$sign${AppMoneyFormat.currency(currencySymbol, net.abs(), decimalDigits: 0)}',
            // Green only for a net inflow, which also carries its "+".
            style: AppTypography.moneyStyle(MoneySize.body).copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: net > 0 ? colors.income : colors.textSecondary),
          ),
        ],
      ),
    );
  }
}
