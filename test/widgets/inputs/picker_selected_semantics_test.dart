import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/currency_list.dart';
import 'package:expense_tracker/widgets/inputs/wallet_picker.dart';

void main() {
  testWidgets('the picked currency row is announced as selected',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          child: CurrencyList(selected: 'USD', onPick: (_) {}),
        ),
      ),
    ));
    final selected = tester.getSemantics(find
        .ancestor(of: find.text('USD'), matching: find.byType(InkWell))
        .first);
    expect(selected, isSemantics(isSelected: true));
    final other = tester.getSemantics(find
        .ancestor(of: find.text('EUR'), matching: find.byType(InkWell))
        .first);
    expect(other, isNot(isSemantics(isSelected: true)));
    handle.dispose();
  });

  testWidgets('the picked wallet row is announced as selected', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showWalletPicker(
              context,
              wallets: const [
                WalletOption(id: 'a', name: 'Main'),
                WalletOption(id: 'b', name: 'Savings'),
              ],
              selectedId: 'b',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final picked = tester.getSemantics(find
        .ancestor(of: find.text('Savings'), matching: find.byType(InkWell))
        .first);
    expect(picked, isSemantics(isSelected: true, isButton: true));
    final other = tester.getSemantics(find
        .ancestor(of: find.text('Main'), matching: find.byType(InkWell))
        .first);
    expect(other, isNot(isSemantics(isSelected: true)));
    handle.dispose();
  });
}
