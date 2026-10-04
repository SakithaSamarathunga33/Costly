import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/date_field.dart';

void main() {
  testWidgets(
      'Yesterday and Today chips report dates; hidden when out of range',
      (tester) async {
    DateTime? picked;
    final now = DateTime.now();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: DateField(
          value: DateTime(2026, 1, 5),
          onChanged: (d) => picked = d,
          firstDate: DateTime(2020),
          lastDate: now,
        ),
      ),
    ));
    expect(find.text('5 Jan 2026'), findsOneWidget);
    await tester.tap(find.text('Yest.'));
    final y = now.subtract(const Duration(days: 1));
    expect(picked!.year, y.year);
    expect(picked!.month, y.month);
    expect(picked!.day, y.day);
    await tester.tap(find.text('Today'));
    expect(picked!.day, now.day);
  });

  testWidgets('chips hidden when today is after lastDate', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: DateField(
          value: DateTime(2026, 1, 5),
          onChanged: (_) {},
          firstDate: DateTime(2020),
          lastDate: DateTime(2021),
        ),
      ),
    ));
    expect(find.text('Today'), findsNothing);
    expect(find.text('Yest.'), findsNothing);
  });

  testWidgets('picker opens when value is before firstDate', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: DateField(
          value: DateTime(2019, 1, 5),
          onChanged: (_) {},
          firstDate: DateTime(2020),
          lastDate: DateTime(2021),
        ),
      ),
    ));
    await tester.tap(find.text('5 Jan 2019'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });
}
