import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../money/money_text.dart';

/// Six-month bar strip. The highlighted bar carries the brand gradient, the
/// rest sit on the secondary surface, and switching the window tweens the
/// heights rather than swapping the chart.
///
/// Fills the height it is given (wrap in a `SizedBox`). Value and month labels
/// get fixed-height rows, so bars can never overlap the text.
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
    this.gradientHighlight = true,
    this.averageLabel,
    this.ramp = false,
  });

  /// Inactive bars take [color] at rising opacity (oldest faintest) instead of
  /// the secondary surface; used by the per-category trend cards.
  final bool ramp;

  final List<double> values;
  final List<String> labels;

  /// Tint for the inactive bars, and the fill of the active bar when
  /// [gradientHighlight] is off (used by per-category trend cards).
  final Color color;

  /// Index drawn as active; defaults to the last bar.
  final int? highlight;
  final bool showValues;
  final double gap;

  /// Analytics-size bars (rounder corners, bigger labels).
  final bool large;
  final bool showLabels;

  /// Paints the active bar with the brand gradient.
  final bool gradientHighlight;

  /// Draws a dashed average line across the chart with this caption.
  final String? averageLabel;

  static const double _valueRow = 14; // amount text row above a bar
  static const double _valueGap = 4;
  static const double _labelRow = 14; // month label row
  static const double _labelGap = 8;
  static const double _minBar = 6;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hi = highlight ?? values.length - 1;
    final max = values.fold<double>(0, (m, v) => v > m ? v : m);
    final average =
        values.isEmpty ? 0.0 : values.reduce((a, b) => a + b) / values.length;

    return LayoutBuilder(
      builder: (context, c) {
        final total = c.hasBoundedHeight ? c.maxHeight : 100.0;
        final reserved = (showLabels ? _labelRow + _labelGap : 0) +
            (showValues ? _valueRow + _valueGap : 0);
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
                            style: AppTypography.bodySmall.copyWith(
                              fontSize: 12,
                              height: 1,
                              color: colors.textSecondary,
                              fontFeatures: AppTypography.tabular,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: _valueGap),
                    ],
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: _minBar,
                        end: max <= 0
                            ? _minBar
                            : (values[i] / max * barMax)
                                .clamp(_minBar, barMax.toDouble()),
                      ),
                      duration: AppMotion.of(context, AppMotion.premium),
                      curve: AppMotion.standard,
                      builder: (context, h, _) => Container(
                        width: double.infinity,
                        height: h,
                        decoration: BoxDecoration(
                          color: i == hi
                              ? (gradientHighlight ? null : color)
                              : ramp
                                  ? color.withValues(
                                      alpha:
                                          0.18 + 0.42 * i / (values.length - 1))
                                  : colors.surfaceVariant,
                          gradient: i == hi && gradientHighlight
                              ? LinearGradient(
                                  colors: [
                                    colors.primaryGradientEnd,
                                    colors.primary
                                  ],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                )
                              : null,
                          borderRadius: BorderRadius.circular(large ? 10 : 6),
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
                          style: AppTypography.bodySmall.copyWith(
                            fontSize: 12,
                            height: 1.2,
                            color: i == hi
                                ? colors.textPrimary
                                : colors.textSecondary,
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

        final chart = averageLabel == null || max <= 0
            ? row
            : Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: reserved + (average / max * barMax),
                    child: _AverageLine(label: averageLabel!),
                  ),
                  row,
                ],
              );

        if (!showLabels || labels.every((l) => l.isEmpty)) return chart;
        return Semantics(
          container: true,
          label: 'Six month chart: '
              '${[
            for (var i = 0; i < values.length; i++)
              '${labels[i]} ${AppMoneyFormat.compact(values[i])}'
          ].join(', ')}',
          excludeSemantics: true,
          child: chart,
        );
      },
    );
  }
}

class _AverageLine extends StatelessWidget {
  const _AverageLine({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CustomPaint(
          size: const Size(double.infinity, 1),
          painter: _DashPainter(colors.lavender.withValues(alpha: 0.55)),
        ),
        Positioned(
          right: 0,
          top: -18,
          child: Text(
            label,
            style: AppTypography.bodySmall
                .copyWith(fontSize: 11, color: colors.lavender),
          ),
        ),
      ],
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter old) => old.color != color;
}
