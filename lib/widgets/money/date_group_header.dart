import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';

/// Day header from the design: 12/700 label left, signed net (same muted style) right.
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
    final style = AppTypography.labelSmall.copyWith(
      fontSize: 12,
      letterSpacing: 0,
      color: colors.textSecondary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final sign = net > 0 ? '+' : (net < 0 ? '−' : '');
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(_label, style: style),
          Text('$sign${AppMoneyFormat.currency(currencySymbol, net.abs())}', style: style),
        ],
      ),
    );
  }
}
