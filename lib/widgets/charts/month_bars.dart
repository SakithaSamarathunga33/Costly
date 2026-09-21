import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../money/money_text.dart';

/// Six-month bar strip: the highlighted bar in [color], the others a soft tint of it.
///
/// Fills the height it is given (wrap in a `SizedBox`). Value and month labels get
/// fixed-height rows, and bars only use the space left over, so bars never overlap
/// the amount text and the strip cannot overflow.
class MonthBars extends StatelessWidget {
  const MonthBars({
    super.key,
    required this.values,
    required this.labels,
    required this.color,
    this.highlight,
    this.showValues = false,
    this.gap = 7,
    this.large = false,
    this.showLabels = true,
  });

  final List<double> values;
  final List<String> labels;
  final Color color;

  /// Index drawn in [color]; defaults to the last bar.
  final int? highlight;
  final bool showValues;
  final double gap;

  /// Analytics-size bars (rounder corners, bigger labels).
  final bool large;
  final bool showLabels;

  static const double _valueRow = 14; // amount text row above a bar
  static const double _valueGap = 4;
  static const double _labelRow = 14; // month label row
  static const double _labelGap = 6;
  static const double _minBar = 6;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hi = highlight ?? values.length - 1;
    final max = values.fold<double>(0, (m, v) => v > m ? v : m);

    return LayoutBuilder(
      builder: (context, c) {
        final total = c.hasBoundedHeight ? c.maxHeight : 100.0;
        final reserved = (showLabels ? _labelRow + _labelGap : 0) + (showValues ? _valueRow + _valueGap : 0);
        final barMax = (total - reserved).clamp(_minBar, double.infinity);

        final row = Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (showValues) ...[
                      SizedBox(
                        height: _valueRow,
                        width: double.infinity,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            AppMoneyFormat.compact(values[i]),
                            maxLines: 1,
                            style: AppTypography.labelSmall.copyWith(
                              fontSize: 12,
                              height: 1,
                              letterSpacing: 0,
                              color: colors.textSecondary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: _valueGap),
                    ],
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOutCubic,
                      width: double.infinity,
                      height: max <= 0 ? _minBar : (values[i] / max * barMax).clamp(_minBar, barMax),
                      decoration: BoxDecoration(
                        color: i == hi ? color : color.withValues(alpha: colors.isDark ? 0.30 : 0.22),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(large ? 8 : 6),
                          bottom: Radius.circular(large ? 4 : 3),
                        ),
                      ),
                    ),
                    if (showLabels) ...[
                      const SizedBox(height: _labelGap),
                      SizedBox(
                        height: _labelRow,
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          style: AppTypography.labelSmall.copyWith(
                            fontSize: 12,
                            height: 1.2,
                            letterSpacing: 0,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
        if (!showLabels || labels.every((l) => l.isEmpty)) return row;
        return Semantics(
          container: true,
          label: 'Six month chart: ${[for (var i = 0; i < values.length; i++) '${labels[i]} ${AppMoneyFormat.compact(values[i])}'].join(', ')}',
          excludeSemantics: true,
          child: row,
        );
      },
    );
  }
}
