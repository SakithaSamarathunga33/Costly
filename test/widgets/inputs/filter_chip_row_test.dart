import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/filter_chip_row.dart';

void main() {
  testWidgets('tapping a chip reports its index; chips are at least 44dp tall',
      (tester) async {
    int? picked;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: FilterChipRow(
            labels: const ['All', 'Expenses', 'Income'],
            selectedIndex: 0,
            onSelected: (i) => picked = i),
      ),
    ));
    final hit = tester.getSize(find
        .ancestor(
            of: find.text('Income'), matching: find.byType(GestureDetector))
        .first);
    expect(hit.height, greaterThanOrEqualTo(44));
    await tester.tap(find.text('Income'));
    expect(picked, 2);
  });
}
