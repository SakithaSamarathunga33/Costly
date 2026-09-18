import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class ProgressBarWithLabel extends StatelessWidget {
  const ProgressBarWithLabel({
    super.key,
    required this.label,
    required this.spent,
    required this.limit,
    this.currencySymbol = '\$',
  });

  final String label;
  final double spent;
  final double limit;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final pct = limit <= 0 ? 0.0 : (spent / limit).clamp(0.0, 1.0);
    final rawPct = limit <= 0 ? 0.0 : (spent / limit) * 100;
    final over = spent >= limit;
    final color = over
        ? colors.danger
        : rawPct >= 80
            ? colors.warning
            : colors.primary;
    final caption = over
        ? 'Over by ${NumberFormat.currency(symbol: '$currencySymbol ', decimalDigits: 0).format(spent - limit)}'
        : '${rawPct.toStringAsFixed(0)}% used';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppTypography.titleMedium.copyWith(color: colors.textPrimary)),
            Text(caption, style: AppTypography.labelMedium.copyWith(color: color)),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: LinearProgressIndicator(
            value: pct == 0 ? 0.02 : pct,
            minHeight: 8,
            backgroundColor: colors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
