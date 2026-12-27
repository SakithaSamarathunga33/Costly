import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/date_group_header.dart';

void main() {
  testWidgets('older dates show weekday label and signed net', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home:
          Scaffold(body: DateGroupHeader(date: DateTime(2026, 3, 14), net: -5)),
    ));
    expect(find.text('Saturday, 14 March'), findsOneWidget);
    expect(find.text('− \$ 5'), findsOneWidget);
  });

  testWidgets('today shows Today', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: DateGroupHeader(date: DateTime.now(), net: 10)),
    ));
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('relative labels can be disabled', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
          body: DateGroupHeader(
              date: DateTime.now(), net: 10, useRelativeLabels: false)),
    ));
    expect(find.text('Today'), findsNothing);
  });

  testWidgets('a balanced day shows no plus sign', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home:
          Scaffold(body: DateGroupHeader(date: DateTime(2026, 3, 14), net: 0)),
    ));
    expect(find.text('\$ 0'), findsOneWidget);
    expect(find.textContaining('+'), findsNothing);
  });
}
