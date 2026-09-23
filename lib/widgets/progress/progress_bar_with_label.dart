import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../money/money_text.dart';
import 'app_progress_bar.dart';

/// Label + "spent / limit" + bar + status line, as the budget rows use.
///
/// Under 80% the bar carries the brand gradient; from 80% it turns gold and at
/// 100% red, and the status line always names the state in words next to a
/// warning glyph, so the colour is never the only signal.
class ProgressBarWithLabel extends StatelessWidget {
  const ProgressBarWithLabel({
    super.key,
    required this.label,
    required this.spent,
    required this.limit,
    this.currencySymbol = '\$',
    this.leading,
    this.statusOverride,
    this.compact = false,
  });

  final String label;
  final double spent;
  final double limit;
  final String currencySymbol;

  /// Optional 40px category squircle in front of the label.
  final Widget? leading;

  /// Replaces the generated "On track · X left" line.
  final String? statusOverride;

  /// Drops the status line (used inside tight cards).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ratio = limit <= 0 ? 0.0 : spent / limit;
    final over = ratio >= 1;
    final near = ratio >= 0.8 && !over;
    final tone = colors.budgetTone(ratio);

    final status = statusOverride ??
        (over
            ? 'Over by ${AppMoneyFormat.currency(currencySymbol, spent - limit, decimalDigits: 0)}'
            : near
                ? 'Near limit · ${AppMoneyFormat.currency(currencySymbol, limit - spent, decimalDigits: 0)} left'
                : 'On track · ${AppMoneyFormat.currency(currencySymbol, limit - spent, decimalDigits: 0)} left');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelLarge
                    .copyWith(color: colors.textPrimary),
              ),
            ),
            const SizedBox(width: 8),
            RichText(
              text: TextSpan(
                style: AppTypography.moneyStyle(MoneySize.body)
                    .copyWith(fontSize: 14, color: colors.textPrimary),
                children: [
                  TextSpan(
                      text: AppMoneyFormat.currency(currencySymbol, spent,
                          decimalDigits: 0)),
                  TextSpan(
                    text:
                        ' / ${AppMoneyFormat.currency(currencySymbol, limit, decimalDigits: 0)}',
                    style: TextStyle(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        AppProgressBar(
          value: ratio,
          color: tone,
          gradient: over || near ? null : colors.pillGradient,
        ),
        if (!compact) ...[
          const SizedBox(height: AppSpacing.sm + 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (over || near) ...[
                      Icon(Symbols.warning_rounded, size: 13, color: tone),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: over || near ? tone : colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${(ratio * 100).toStringAsFixed(0)}%',
                style: AppTypography.bodySmall.copyWith(
                  fontSize: 12,
                  color: colors.textSecondary,
                  fontFeatures: AppTypography.tabular,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
