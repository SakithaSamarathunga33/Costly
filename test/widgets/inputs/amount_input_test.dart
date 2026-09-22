import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('keypad builds the amount and the card shows it grouped', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [
            AmountInput(controller: controller, currencySymbol: 'Rs', type: MoneyType.income),
            AmountKeypad(controller: controller),
          ]),
        ),
      ),
    ));
    expect(find.text('0.00'), findsOneWidget);
    for (final k in ['1', '2', '3', '4', '.', '5']) {
      await tester.tap(find.text(k));
    }
    await tester.pump();
    expect(controller.text, '1234.5');
    expect(find.text('1,234.5'), findsOneWidget);
    await tester.tap(find.byIcon(Symbols.backspace_rounded));
    await tester.pump();
    expect(controller.text, '1234.');
  });

  testWidgets('keypad limits to two decimals and one dot', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: AmountKeypad(controller: controller)),
    ));
    for (final k in ['1', '.', '2', '5', '9', '.']) {
      await tester.tap(find.text(k));
    }
    expect(controller.text, '1.25');
  });

  test('display formats grouped whole and fractional values', () {
    expect(AmountInput.display(''), '0.00');
    expect(AmountInput.display('1850'), '1,850');
    expect(AmountInput.display('1850.5'), '1,850.5');
  });
}
