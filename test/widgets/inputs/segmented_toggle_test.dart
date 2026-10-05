import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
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

  BoxDecoration thumb(WidgetTester tester) => tester
      .widget<AnimatedContainer>(find.descendant(
          of: find.byType(SegmentedToggle<int>),
          matching: find.byType(AnimatedContainer)))
      .decoration! as BoxDecoration;

  testWidgets('filled toggle selects with the brand tint, not a gradient',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SegmentedToggle<int>(
          filled: true,
          options: const [SegmentOption(0, 'All'), SegmentOption(1, 'Income')],
          value: 0,
          onChanged: (_) {},
        ),
      ),
    ));
    final c = AppColors.light();
    expect(thumb(tester).gradient, isNull);
    expect(thumb(tester).color, c.primaryContainer);
    expect(tester.widget<Text>(find.text('All')).style!.color, c.lavender);
  });

  testWidgets('a tinted toggle keeps its own tint', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SegmentedToggle<int>(
          options: const [
            SegmentOption(0, 'Expense', iconColor: Color(0xFFB93A43)),
            SegmentOption(1, 'Income', iconColor: Color(0xFF13775C)),
          ],
          value: 0,
          onChanged: (_) {},
        ),
      ),
    ));
    expect(thumb(tester).border, isNotNull);
    expect(tester.widget<Text>(find.text('Expense')).style!.color,
        const Color(0xFFB93A43));
  });
}
