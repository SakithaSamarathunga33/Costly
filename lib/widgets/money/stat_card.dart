import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../layout/app_card.dart';
import 'financial_amount.dart';

/// Income / expense summary card: a tinted arrow, the label, a 22pt figure and
/// an optional comparison line.
///
/// Only income is allowed to colour its delta green. An expense delta stays
/// foreground-coloured — a smaller spend is good news, and painting it red
/// would say the opposite.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.amount,
    required this.currencySymbol,
    required this.tone,
    this.icon,
    this.deltaPercent,
    this.deltaCaption,
    this.colorDelta = false,
    this.onTap,
  });

  final String label;
  final double amount;
  final String currencySymbol;

  /// Icon + arrow tint (income green, expense red).
  final Color tone;
  final IconData? icon;

  /// Signed change against the previous period. Hidden when null.
  final double? deltaPercent;
  final String? deltaCaption;

  /// Lets the delta take [tone] instead of the foreground colour.
  final bool colorDelta;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final up = (deltaPercent ?? 0) >= 0;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tone.withValues(alpha: colors.isDark ? 0.14 : 0.16),
                ),
                child: Icon(
                  icon ??
                      (up
                          ? Symbols.south_west_rounded
                          : Symbols.north_east_rounded),
                  size: 16,
                  color: tone,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall
                      .copyWith(color: colors.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FinancialAmount(
            amount: amount,
            currency: currencySymbol,
            size: FinancialAmountSize.card,
            showDecimals: false,
            mutedColor: colors.textSecondary,
          ),
          if (deltaPercent != null) ...[
            const SizedBox(height: 10),
            RichText(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              text: TextSpan(
                style: AppTypography.bodySmall
                    .copyWith(fontSize: 12, color: colors.textSecondary),
                children: [
                  TextSpan(
                    text:
                        '${up ? '↑' : '↓'} ${deltaPercent!.abs().toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: colorDelta ? tone : colors.textPrimary,
                    ),
                  ),
                  if (deltaCaption != null) TextSpan(text: ' $deltaCaption'),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
