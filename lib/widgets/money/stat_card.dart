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
    this.tinted = false,
    this.bars,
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

  /// Home look: a [tone]-washed card, a larger icon and figure.
  final bool tinted;

  /// Recent totals, oldest first, drawn as mini bars beside the figure.
  final List<double>? bars;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final up = (deltaPercent ?? 0) >= 0;
    final iconSize = tinted ? 28.0 : 30.0;
    final deltaColor = colorDelta ? tone : colors.textPrimary;

    return AppCard(
      padding: tinted
          ? const EdgeInsets.fromLTRB(12, 10, 12, 10)
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: onTap,
      color: tinted
          ? Color.alphaBlend(
              tone.withValues(alpha: colors.isDark ? 0.10 : 0.06),
              colors.surface)
          : null,
      borderColor: tinted ? tone.withValues(alpha: 0.18) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: iconSize,
                height: iconSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tone.withValues(alpha: colors.isDark ? 0.14 : 0.16),
                ),
                child: Icon(
                  icon ??
                      (up
                          ? Symbols.south_west_rounded
                          : Symbols.north_east_rounded),
                  size: iconSize / 2,
                  color: tone,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tinted
                      ? AppTypography.bodySmall
                          .copyWith(fontSize: 13, color: colors.textPrimary)
                      : AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary),
                ),
              ),
            ],
          ),
          SizedBox(height: tinted ? 8 : 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FinancialAmount(
                  amount: amount,
                  currency: currencySymbol,
                  size: FinancialAmountSize.card,
                  showDecimals: false,
                  // The money tone (income green / expense soft red).
                  color: tone,
                  // The small code stays on secondary ink: the tone at 72%
                  // drops to ~3:1 on the tinted card.
                  mutedColor: colors.textSecondary,
                ),
              ),
              if (bars != null && bars!.any((b) => b > 0)) ...[
                const SizedBox(width: 8),
                _MiniBars(values: bars!, tone: tone),
              ],
            ],
          ),
          if (deltaPercent != null) ...[
            SizedBox(height: tinted ? 6 : 10),
            RichText(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              text: TextSpan(
                style: AppTypography.bodySmall
                    .copyWith(fontSize: 12, color: colors.textSecondary),
                children: [
                  if (tinted)
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Icon(
                        up
                            ? Symbols.north_east_rounded
                            : Symbols.south_east_rounded,
                        size: 12,
                        color: deltaColor,
                      ),
                    ),
                  TextSpan(
                    text: tinted
                        ? ' ${up ? '+' : '−'}${deltaPercent!.abs().toStringAsFixed(1)}%'
                        : '${up ? '↑' : '↓'} ${deltaPercent!.abs().toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: deltaColor,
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

/// Decorative trend bars; the figures are in the amount and the delta line.
class _MiniBars extends StatelessWidget {
  const _MiniBars({required this.values, required this.tone});

  final List<double> values;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final max = values.reduce((a, b) => a > b ? a : b);
    return ExcludeSemantics(
      child: SizedBox(
        height: 20,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Container(
                width: 4,
                height: 4 + 16 * (values[i] / max),
                decoration: BoxDecoration(
                  color: tone.withValues(
                      alpha: 0.25 + 0.6 * (i + 1) / values.length),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
