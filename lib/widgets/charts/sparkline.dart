import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_spacing.dart';

/// Smoothed area sparkline for the balance card.
///
/// The line draws itself left → right by walking the path's metrics from 0 → 1,
/// and the area under it fades in with the same progress. The path is rebuilt
/// only when the values or the size change, so redrawing a period is cheap.
class Sparkline extends StatefulWidget {
  const Sparkline({
    super.key,
    required this.values,
    required this.lineGradient,
    required this.fillColor,
    this.dotColor,
    this.dotRingColor,
    this.height = 60,
    this.strokeWidth = 2.5,
    this.semanticLabel,
    this.gridLines = 0,
    this.gridColor,
    this.onScrub,
  });

  /// At least two points. Flat input still draws a centred line.
  final List<double> values;
  final List<Color> lineGradient;
  final Color fillColor;
  final Color? dotColor;
  final Color? dotRingColor;
  final double height;
  final double strokeWidth;

  /// Spoken summary of the line. Defaults to first, last, low and high.
  final String? semanticLabel;

  /// Dashed verticals centred in [gridLines] equal columns (lined up with an
  /// axis row of Expanded labels), plus a drop line under the end dot.
  final int gridLines;
  final Color? gridColor;

  /// Set to let a horizontal drag inspect the line (after Revolut's graph
  /// drag, Open UI 1667894422): it gets the nearest point's index while the
  /// finger moves, with a guide line and a glowing dot drawn there, and null
  /// on release so the caller shows its own figure again. Null: no gesture,
  /// so the chart never takes a drag from the page.
  final ValueChanged<int?>? onScrub;

  @override
  State<Sparkline> createState() => _SparklineState();
}

class _SparklineState extends State<Sparkline>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: AppMotion.cinematic,
  );

  @override
  void initState() {
    super.initState();
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(covariant Sparkline old) {
    super.didUpdateWidget(old);
    // Switching 1W / 1M / 3M / 1Y redraws the stroke rather than snapping.
    if (!listEquals(old.values, widget.values)) _ctrl.forward(from: 0);
    // Scrubbing switched off, or the points changed, mid-drag: no release
    // will come, so drop the guide (the owner resets its own header).
    final i = _scrub;
    if (i != null && (widget.onScrub == null || i >= widget.values.length)) {
      _scrub = null;
    }
  }

  static bool listEquals(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  int? _scrub;

  void _scrubTo(double dx, double width) {
    final i =
        sparklineIndexAt(dx, width, widget.values.length, widget.gridLines);
    if (i == _scrub) return;
    HapticFeedback.selectionClick();
    setState(() => _scrub = i);
    widget.onScrub?.call(i);
  }

  void _endScrub() {
    if (_scrub == null) return;
    setState(() => _scrub = null);
    widget.onScrub?.call(null);
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final v = widget.values;
    String n(double x) => x.toStringAsFixed(0);
    return Semantics(
      label: widget.semanticLabel ??
          (v.isEmpty
              ? 'Trend chart, no data'
              : 'Trend chart: from ${n(v.first)} to ${n(v.last)}, '
                  'low ${n(v.reduce((a, b) => a < b ? a : b))}, '
                  'high ${n(v.reduce((a, b) => a > b ? a : b))}'),
      image: true,
      excludeSemantics: true,
      child: RepaintBoundary(
        child: LayoutBuilder(builder: (context, box) {
          final chart = SizedBox(
            height: widget.height,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) => CustomPaint(
                painter: _SparklinePainter(
                  values: widget.values,
                  progress:
                      reduced ? 1 : AppMotion.standard.transform(_ctrl.value),
                  lineGradient: widget.lineGradient,
                  fillColor: widget.fillColor,
                  dotColor: widget.dotColor,
                  dotRingColor: widget.dotRingColor,
                  strokeWidth: widget.strokeWidth,
                  gridLines: widget.gridLines,
                  gridColor: widget.gridColor,
                  scrubIndex: _scrub,
                  scrubRing: Theme.of(context).colorScheme.surface,
                ),
              ),
            ),
          );
          // No scrubbing: no gesture at all, so drags stay with the page.
          if (widget.onScrub == null) return chart;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            // The first point is the one under the finger, not where the
            // drag threshold was crossed.
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: (d) =>
                _scrubTo(d.localPosition.dx, box.maxWidth),
            onHorizontalDragUpdate: (d) =>
                _scrubTo(d.localPosition.dx, box.maxWidth),
            onHorizontalDragEnd: (_) => _endScrub(),
            onHorizontalDragCancel: _endScrub,
            child: chart,
          );
        }),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({
    required this.values,
    required this.progress,
    required this.lineGradient,
    required this.fillColor,
    required this.dotColor,
    required this.dotRingColor,
    required this.strokeWidth,
    required this.gridLines,
    required this.gridColor,
    this.scrubIndex,
    this.scrubRing = Colors.white,
  });

  final List<double> values;
  final double progress;
  final List<Color> lineGradient;
  final Color fillColor;
  final Color? dotColor;
  final Color? dotRingColor;
  final double strokeWidth;
  final int gridLines;
  final Color? gridColor;

  /// The point a drag is inspecting, or null.
  final int? scrubIndex;
  final Color scrubRing;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2 || size.width <= 0) return;

    if (gridColor != null) {
      final grid = Paint()
        ..color = gridColor!
        ..strokeWidth = 1;
      for (var g = 0; g < gridLines; g++) {
        final x = size.width * (g + 0.5) / gridLines;
        for (var y = 0.0; y < size.height; y += 6) {
          canvas.drawLine(Offset(x, y), Offset(x, y + 3), grid);
        }
      }
    }

    final inset = strokeWidth + 2;
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final minV = values.reduce((a, b) => a < b ? a : b);
    final span = (maxV - minV).abs() < 1e-9 ? 1.0 : maxV - minV;

    // With a grid the line ends on the last column's centre (today's label).
    final w =
        gridLines > 0 ? size.width * (gridLines - 0.5) / gridLines : size.width;
    final points = <Offset>[
      for (var i = 0; i < values.length; i++)
        Offset(
          w * i / (values.length - 1),
          inset + (size.height - inset * 2) * (1 - (values[i] - minV) / span),
        ),
    ];

    final line = sparklinePath(points);

    // Area first, clipped to the swept width so it reveals with the stroke.
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));
    final area = Path.from(line)
      ..lineTo(w, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [fillColor, fillColor.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.restore();

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader =
          LinearGradient(colors: lineGradient).createShader(Offset.zero & size);

    final metrics = line.computeMetrics().toList();
    final total = metrics.fold<double>(0, (s, m) => s + m.length);
    var remaining = total * progress;
    for (final m in metrics) {
      if (remaining <= 0) break;
      final take = remaining < m.length ? remaining : m.length;
      canvas.drawPath(m.extractPath(0, take), stroke);
      remaining -= take;
    }

    final scrub = scrubIndex;
    if (scrub != null && scrub < points.length && progress >= 0.999) {
      // Guide line, a soft glow and a ringed dot on the inspected point.
      final p = points[scrub];
      final tone = lineGradient.last;
      canvas.drawLine(
          Offset(p.dx, 0),
          Offset(p.dx, size.height),
          Paint()
            ..color = tone.withValues(alpha: 0.55)
            ..strokeWidth = 1);
      canvas.drawCircle(
          p,
          12,
          Paint()
            ..color = tone.withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      canvas.drawCircle(p, 6.5, Paint()..color = scrubRing);
      canvas.drawCircle(p, 4.5, Paint()..color = tone);
    } else if (progress >= 0.999 && dotColor != null) {
      final end = points.last;
      if (gridColor != null) {
        canvas.drawLine(
            end,
            Offset(end.dx, size.height),
            Paint()
              ..color = dotColor!.withValues(alpha: 0.5)
              ..strokeWidth = 1);
      }
      if (dotRingColor != null) {
        canvas.drawCircle(
            end, 4.5 + strokeWidth * 0.8, Paint()..color = dotRingColor!);
      }
      canvas.drawCircle(end, 4.5, Paint()..color = dotColor!);
    }
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) =>
      old.progress != progress ||
      old.values != values ||
      old.fillColor != fillColor ||
      old.gridLines != gridLines ||
      old.scrubIndex != scrubIndex;
}

/// The index of the point nearest [dx] on a line drawn across [width] (to
/// the last grid column's centre when [gridLines] > 0, as the painter does),
/// clamped to the first and last point.
@visibleForTesting
int sparklineIndexAt(double dx, double width, int count, int gridLines) {
  if (count < 2) return 0;
  final w = gridLines > 0 ? width * (gridLines - 0.5) / gridLines : width;
  return (dx / w * (count - 1)).round().clamp(0, count - 1);
}

/// The smoothed line through [points]: Catmull-Rom style, each segment's
/// control points a third of the way toward its neighbours (the design's `S`
/// curves), with their height held between the segment's own ends. Unclamped,
/// a flat run before a jump dipped below it, drawing spending under zero.
@visibleForTesting
Path sparklinePath(List<Offset> points) {
  final line = Path()..moveTo(points.first.dx, points.first.dy);
  for (var i = 0; i < points.length - 1; i++) {
    final p0 = i == 0 ? points[0] : points[i - 1];
    final p1 = points[i];
    final p2 = points[i + 1];
    final p3 = i + 2 < points.length ? points[i + 2] : p2;
    final lo = p1.dy < p2.dy ? p1.dy : p2.dy;
    final hi = p1.dy < p2.dy ? p2.dy : p1.dy;
    line.cubicTo(
      p1.dx + (p2.dx - p0.dx) / 6,
      (p1.dy + (p2.dy - p0.dy) / 6).clamp(lo, hi),
      p2.dx - (p3.dx - p1.dx) / 6,
      (p2.dy - (p3.dy - p1.dy) / 6).clamp(lo, hi),
      p2.dx,
      p2.dy,
    );
  }
  return line;
}
