import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/stat_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the figure takes the card\'s money tone', (tester) async {
    final c = AppColors.light();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: StatCard(
          label: 'Expenses',
          amount: 46300,
          currencySymbol: 'Rs',
          tone: c.expense,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text('46,300')).style!.color, c.expense);
  });

  testWidgets('the currency code stays on the secondary ink', (tester) async {
    final c = AppColors.light();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: StatCard(
          label: 'Expenses',
          amount: 46300,
          currencySymbol: 'Rs',
          tone: c.expense,
          tinted: true,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text('Rs')).style!.color, c.textSecondary);
  });
}
