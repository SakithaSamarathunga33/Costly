import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/transactions/transaction_summary_strip.dart';

Widget _host(double income, double expense, {Widget? header}) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TransactionSummaryStrip(
          income: income,
          expense: expense,
          count: 3,
          header: header,
          currencySymbol: 'Rs',
        ),
      ),
    );

void main() {
  testWidgets('shows total income and total expenses, each labelled',
      (tester) async {
    await tester.pumpWidget(_host(1000, 400));
    expect(find.text('Total Income'), findsOneWidget);
    expect(find.text('Rs 1,000'), findsOneWidget);
    expect(find.text('Total Expenses'), findsOneWidget);
    expect(find.text('Rs 400'), findsOneWidget);
  });

  testWidgets('the header row is shown when given', (tester) async {
    await tester
        .pumpWidget(_host(100, 400, header: const Text('October 2026')));
    expect(find.text('October 2026'), findsOneWidget);
  });

  testWidgets('the expense total is soft red, the income total green',
      (tester) async {
    await tester.pumpWidget(_host(1000, 400));
    final c = AppColors.light();
    expect(tester.widget<Text>(find.text('Rs 400')).style!.color, c.expense);
    expect(tester.widget<Text>(find.text('Rs 1,000')).style!.color, c.income);
  });
}
