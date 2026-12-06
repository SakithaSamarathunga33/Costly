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
    expect(find.text('− \$ 42.50'), findsOneWidget);
  });

  testWidgets('income shows plus sign', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body:
            MoneyText(amount: 10, type: MoneyType.income, currencySymbol: 'Rs'),
      ),
    ));
    expect(find.text('+ Rs 10'), findsOneWidget);
  });

  testWidgets('thousands are grouped', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: MoneyText(
            amount: 1234567, type: MoneyType.neutral, currencySymbol: 'Rs'),
      ),
    ));
    expect(find.text('Rs 1,234,567'), findsOneWidget);
  });

  testWidgets('colorOverride wins over the type colour', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: MoneyText(
            amount: 42.5, type: MoneyType.expense, colorOverride: Colors.white),
      ),
    ));
    final text = tester.widget<Text>(find.text('− \$ 42.50'));
    expect(text.style?.color, Colors.white);
  });

  test('compact format abbreviates thousands', () {
    expect(AppMoneyFormat.compact(12400), '12.4K');
    expect(AppMoneyFormat.compact(950), '950');
  });

  test('currency helper groups thousands and spaces the symbol', () {
    expect(AppMoneyFormat.currency('Rs', 1234567.5), 'Rs 1,234,567.50');
    expect(AppMoneyFormat.currency('Rs', 1850), 'Rs 1,850');
    expect(AppMoneyFormat.currency('\$', 42, decimalDigits: 0), '\$ 42');
  });

  testWidgets('a transfer has no sign and reads as a transfer', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: MoneyText(
            amount: 200, type: MoneyType.transfer, currencySymbol: 'Rs'),
      ),
    ));
    expect(find.text('Rs 200'), findsOneWidget);
    expect(MoneyText.spoken(MoneyType.transfer, 200, 'Rs'), 'transfer Rs 200');
  });

  test('currency() keeps symbol and digit choices apart across calls', () {
    expect(AppMoneyFormat.currency('Rs', 1850), 'Rs 1,850');
    expect(
        AppMoneyFormat.currency('Rs', 1850, decimalDigits: 2), 'Rs 1,850.00');
    expect(AppMoneyFormat.currency('Rs', 18.5), 'Rs 18.50');
    expect(AppMoneyFormat.currency('\$', 1850), '\$ 1,850');
    expect(AppMoneyFormat.currency('Rs', 1850), 'Rs 1,850');
    expect(AppMoneyFormat.grouped(1234567), '1,234,567');
  });
}
