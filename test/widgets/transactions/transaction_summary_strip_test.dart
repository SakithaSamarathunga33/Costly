import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/transactions/transaction_summary_strip.dart';

Widget _host(double income, double expense, {String? period}) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TransactionSummaryStrip(
          income: income,
          expense: expense,
          count: 3,
          periodLabel: period,
          currencySymbol: 'Rs',
        ),
      ),
    );

void main() {
  testWidgets('shows money in and money out, each signed and labelled',
      (tester) async {
    await tester.pumpWidget(_host(1000, 400));
    expect(find.textContaining('In'), findsOneWidget);
    expect(find.textContaining('+ Rs 1,000'), findsOneWidget);
    expect(find.textContaining('Out'), findsOneWidget);
    expect(find.textContaining('\u2212 Rs 400'), findsOneWidget);
  });

  testWidgets('the period label is shown when given', (tester) async {
    await tester.pumpWidget(_host(100, 400, period: 'September'));
    expect(find.text('September'), findsOneWidget);
  });
}
