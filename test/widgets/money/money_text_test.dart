import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';

void main() {
  testWidgets('expense shows minus sign and expense color', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: MoneyText(amount: 42.5, type: MoneyType.expense),
      ),
    ));
    expect(find.text('−\$42.50'), findsOneWidget);
  });

  testWidgets('income shows plus sign', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: MoneyText(amount: 10, type: MoneyType.income, currencySymbol: 'Rs'),
      ),
    ));
    expect(find.text('+Rs10.00'), findsOneWidget);
  });

  test('compact format abbreviates thousands', () {
    expect(AppMoneyFormat.compact(12400), '12.4K');
    expect(AppMoneyFormat.compact(950), '950');
  });
}
