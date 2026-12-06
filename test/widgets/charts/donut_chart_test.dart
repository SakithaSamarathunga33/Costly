import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/charts/donut_chart.dart';

void main() {
  testWidgets('the centre text shrinks to stay inside the ring at 2x text',
      (tester) async {
    const size = 150.0;
    const stroke = 22.0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: 2, maxScaleFactor: 2, child: child!),
      home: const Scaffold(
        body: Center(
          child: AppDonutChart(
            size: size,
            strokeWidth: stroke,
            centerTitle: 'Rs 12,345,678',
            centerCaption: 'This month',
            slices: [DonutSlice('Food', 3, Colors.orange)],
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(seconds: 2));
    final chart = tester.getRect(find.byType(AppDonutChart));
    final inner = chart.deflate(stroke);
    for (final t in ['Rs 12,345,678', 'This month']) {
      final r = tester.getRect(find.text(t));
      expect(inner.contains(r.topLeft), isTrue, reason: '$t $r in $inner');
      expect(inner.contains(r.bottomRight), isTrue, reason: '$t $r in $inner');
    }
  });
}
