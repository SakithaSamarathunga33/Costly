import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class DonutSlice {
  const DonutSlice(this.label, this.value, this.color);
  final String label;
  final double value;
  final Color color;
}

/// Category donut: a 22pt ring whose segments sweep in from 0° with an 90ms
/// stagger, and a centred total.
///
/// The legend is always drawn next to it by the caller, so the chart is never
/// the only way to read the numbers.
class AppDonutChart extends StatefulWidget {
  const AppDonutChart({
    super.key,
    required this.slices,
    required this.centerTitle,
    required this.centerCaption,
    this.size = 236,
    this.strokeWidth = 22,
  });

  final List<DonutSlice> slices;
  final String centerTitle;
  final String centerCaption;
  final double size;
  final double strokeWidth;

  @override
  State<AppDonutChart> createState() => _AppDonutChartState();
}

class _AppDonutChartState extends State<AppDonutChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: AppMotion.cinematic,
  )..forward();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final total = widget.slices.fold(0.0, (s, e) => s + e.value);

    return Semantics(
      label: 'Donut chart. ${widget.centerCaption} ${widget.centerTitle}. '
          '${widget.slices.map((s) => '${s.label} '
              '${total <= 0 ? 0 : (s.value / total * 100).round()} percent').join(', ')}',
      excludeSemantics: true,
      child: RepaintBoundary(
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (context, child) => CustomPaint(
              painter: _DonutPainter(
                slices: [
                  for (final s in widget.slices)
                    DonutSlice(s.label, s.value, colors.categoryTone(s.color)),
                ],
                progress: reduced ? 1 : _ctrl.value,
                strokeWidth: widget.strokeWidth,
                emptyColor: colors.surfaceVariant,
              ),
              child: child,
            ),
            // Shrinks to the hole inside the ring: a long total or 2x text
            // would otherwise run over the segments.
            child: Center(
                child: SizedBox(
                    width: (widget.size - 2 * widget.strokeWidth) * 0.9,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.centerTitle,
                            style: AppTypography.titleLarge.copyWith(
                              fontSize: 24,
                              color: colors.textPrimary,
                              fontFeatures: AppTypography.tabular,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.centerCaption,
                            style: AppTypography.bodySmall
                                .copyWith(color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ))),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.slices,
    required this.progress,
    required this.strokeWidth,
    required this.emptyColor,
  });

  final List<DonutSlice> slices;
  final double progress;
  final double strokeWidth;
  final Color emptyColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final total = slices.fold(0.0, (s, e) => s + e.value);

    if (total <= 0) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..color = emptyColor,
      );
      return;
    }

    var start = -math.pi / 2;
    for (var i = 0; i < slices.length; i++) {
      // 90ms stagger expressed as a slice of the controller's own timeline.
      final delay = (i * 0.09).clamp(0.0, 0.8);
      final t = ((progress - delay) / (1 - delay)).clamp(0.0, 1.0);
      final eased = AppMotion.entrance.transform(t);
      final sweep = 2 * math.pi * (slices[i].value / total);
      if (eased > 0) {
        canvas.drawArc(
          rect,
          start,
          sweep * eased,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = strokeWidth
            ..color = slices[i].color,
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.progress != progress || old.slices != slices;
}

/// Colour dot · name · amount · percentage, plus a thin share bar — the text
/// alternative to the donut that the design keeps permanently on screen.
class ChartLegendRow extends StatelessWidget {
  const ChartLegendRow({
    super.key,
    required this.label,
    required this.amount,
    required this.percent,
    required this.color,
    this.onTap,
  });

  final String label;
  final String amount;
  final double percent;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = colors.categoryTone(color);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration:
                      BoxDecoration(shape: BoxShape.circle, color: tone),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelLarge
                        .copyWith(color: colors.textPrimary),
                  ),
                ),
                Text(
                  amount,
                  style: AppTypography.bodyMedium.copyWith(
                    color: colors.textSecondary,
                    fontFeatures: AppTypography.tabular,
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 40,
                  child: Text(
                    '${(percent * 100).round()}%',
                    textAlign: TextAlign.right,
                    style: AppTypography.moneyStyle(MoneySize.body)
                        .copyWith(fontSize: 14, color: colors.textPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Container(
                height: 6,
                color: colors.surfaceVariant,
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: percent.clamp(0, 1)),
                  duration: AppMotion.of(context, AppMotion.cinematic),
                  curve: AppMotion.standard,
                  builder: (context, v, _) => FractionallySizedBox(
                    widthFactor: v,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: tone,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
