import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';

void main() {
  testWidgets('accepts digits and dot only and tints by type', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: AmountInput(controller: controller, currencySymbol: 'Rs', type: MoneyType.income)),
    ));
    await tester.enterText(find.byType(TextField), '12a.5b');
    expect(controller.text, '12.5');
    final style = tester.widget<TextField>(find.byType(TextField)).style!;
    expect(style.color, AppColors.light().income);
  });
}
