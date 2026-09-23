import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:expense_tracker/widgets/money/transaction_tile.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('shows title, subtitle, and signed amount; tap fires callback', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TransactionTile(
          title: 'Groceries',
          subtitle: 'Food · Today',
          amount: 24.5,
          type: MoneyType.expense,
          icon: Symbols.fastfood_rounded,
          iconColor: Colors.orange,
          onTap: () => tapped = true,
        ),
      ),
    ));
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Food · Today'), findsOneWidget);
    expect(find.text('− \$ 24.50'), findsOneWidget);
    await tester.tap(find.byType(TransactionTile));
    expect(tapped, isTrue);
  });

  testWidgets('selection mode shows a checkbox', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: TransactionTile(
          title: 'Salary',
          subtitle: 'Income · Today',
          amount: 100,
          type: MoneyType.income,
          icon: Symbols.payments_rounded,
          iconColor: Colors.green,
          selectionMode: true,
          selected: true,
        ),
      ),
    ));
    expect(find.byIcon(Symbols.check_circle_rounded), findsOneWidget);
  });
}
