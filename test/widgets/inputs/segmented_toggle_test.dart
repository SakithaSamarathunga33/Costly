import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/segmented_toggle.dart';

void main() {
  testWidgets('tapping a segment reports its value; toggle is 48dp tall',
      (tester) async {
    String? picked;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SegmentedToggle<String>(
          options: const [
            SegmentOption('expense', 'Expense'),
            SegmentOption('income', 'Income')
          ],
          value: 'expense',
          onChanged: (v) => picked = v,
        ),
      ),
    ));
    expect(tester.getSize(find.byType(SegmentedToggle<String>)).height,
        greaterThanOrEqualTo(48));
    await tester.tap(find.text('Income'));
    expect(picked, 'income');
  });
}
