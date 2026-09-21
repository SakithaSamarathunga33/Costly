import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/transactions/transaction_summary_strip.dart';

Widget _host(double income, double expense) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TransactionSummaryStrip(income: income, expense: expense, count: 3, currencySymbol: 'Rs'),
      ),
    );

void main() {
  testWidgets('shows signed income, expenses and net', (tester) async {
    await tester.pumpWidget(_host(1000, 400));
    expect(find.text('+Rs 1,000'), findsOneWidget);
    expect(find.text('−Rs 400'), findsOneWidget);
    expect(find.text('+Rs 600'), findsOneWidget); // net
  });

  testWidgets('negative net is signed with a minus, zero net has no sign', (tester) async {
    await tester.pumpWidget(_host(100, 400));
    expect(find.text('−Rs 300'), findsOneWidget);
    await tester.pumpWidget(_host(400, 400));
    expect(find.text('Rs 0'), findsOneWidget);
  });
}
