import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';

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

  String get _label {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (useRelativeLabels && day == today) return 'Today';
    if (useRelativeLabels && day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('EEE, d MMM').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(_label, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
          MoneyText(
            amount: net,
            type: net == 0 ? MoneyType.neutral : (net > 0 ? MoneyType.income : MoneyType.expense),
            size: MoneySize.body,
            currencySymbol: currencySymbol,
          ),
        ],
      ),
    );
  }
}
