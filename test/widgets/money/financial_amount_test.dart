import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/financial_amount.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, double amount,
        {bool showDecimals = true}) =>
    tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: FinancialAmount(
            amount: amount, currency: 'Rs', showDecimals: showDecimals),
      ),
    ));

void main() {
  // Analytics showed "Rs 30,589" for 30,589.50 while Home and the donut,
  // which round, showed "Rs 30,590".
  testWidgets('without decimals it rounds to the rupee, not truncates',
      (tester) async {
    await _pump(tester, 30589.5, showDecimals: false);
    expect(find.bySemanticsLabel('Rs 30,590'), findsOneWidget);
    expect(find.text('30,590'), findsOneWidget);
  });

  testWidgets('without decimals it rounds once, not cents then rupees',
      (tester) async {
    await _pump(tester, 0.496, showDecimals: false);
    expect(find.bySemanticsLabel('Rs 0'), findsOneWidget);
  });

  testWidgets('cents that round up carry into the rupees', (tester) async {
    await _pump(tester, 12.999);
    expect(find.bySemanticsLabel('Rs 13.00'), findsOneWidget);
  });

  testWidgets('shows rupees and cents as typed', (tester) async {
    await _pump(tester, 1234.5);
    expect(find.text('1,234'), findsOneWidget);
    expect(find.text('.50'), findsOneWidget);
  });
}
