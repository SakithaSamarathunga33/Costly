import 'package:expense_tracker/widgets/charts/sparkline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Samples the path's outline densely and returns its lowest point on screen
/// (largest y).
double _lowest(Path p) {
  var y = double.negativeInfinity;
  for (final m in p.computeMetrics()) {
    for (var d = 0.0; d <= m.length; d += 0.5) {
      final t = m.getTangentForOffset(d);
      if (t != null && t.position.dy > y) y = t.position.dy;
    }
  }
  return y;
}

void main() {
  // Five empty months, then spending: the line stays on the empty months'
  // baseline instead of dipping under it, which read as negative spending.
  test('a flat run before a jump never dips below the baseline', () {
    const base = 100.0;
    final points = [
      for (var i = 0; i < 5; i++) Offset(i * 60.0, base),
      const Offset(300, 10),
    ];
    expect(_lowest(sparklinePath(points)), lessThanOrEqualTo(base + 0.01));
  });

  test('a peak never overshoots above its highest point', () {
    final points = [
      const Offset(0, 90),
      const Offset(60, 20),
      const Offset(120, 90),
      const Offset(180, 80),
    ];
    var top = double.infinity;
    for (final m in sparklinePath(points).computeMetrics()) {
      for (var d = 0.0; d <= m.length; d += 0.5) {
        final y = m.getTangentForOffset(d)!.position.dy;
        if (y < top) top = y;
      }
    }
    expect(top, greaterThanOrEqualTo(20 - 0.01));
  });

  // Scrubbing, after Revolut's graph drag (Open UI 1667894422): the finger
  // picks the nearest point and release hands the header back.
  testWidgets('dragging reports the nearest point, then null on release',
      (tester) async {
    final seen = <int?>[];
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: SizedBox(
          width: 300,
          child: Sparkline(
            values: const [1, 2, 3, 4, 5, 6],
            lineGradient: const [Colors.purple, Colors.purple],
            fillColor: Colors.purple,
            onScrub: seen.add,
          ),
        ),
      ),
    ));
    final box = tester.getRect(find.byType(Sparkline));
    final g = await tester.startGesture(box.centerLeft + const Offset(4, 0));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(30, 0));
      await tester.pump();
    }
    expect(seen.first, 0);
    expect(seen.last, 5, reason: 'the right edge is the last point');
    expect(seen.whereType<int>().toList(), [0, 1, 2, 3, 4, 5],
        reason: 'reported once per point, in order');
    await g.up();
    await tester.pump();
    expect(seen.last, isNull);
  });

  test('a point is picked by its nearest x, clamped to the ends', () {
    expect(sparklineIndexAt(0, 300, 6, 0), 0);
    expect(sparklineIndexAt(29, 300, 6, 0), 0);
    expect(sparklineIndexAt(31, 300, 6, 0), 1);
    expect(sparklineIndexAt(299, 300, 6, 0), 5);
    expect(sparklineIndexAt(-40, 300, 6, 0), 0);
    expect(sparklineIndexAt(900, 300, 6, 0), 5);
  });

  test('with stars, a finger picks the column it is in', () {
    int at(double dx) => sparklineIndexAt(dx, 600, 6, 0, stars: true);
    expect(at(-5), 0);
    expect(at(99), 0);
    expect(at(101), 1);
    expect(at(599), 5);
    expect(at(700), 5);
  });
}
