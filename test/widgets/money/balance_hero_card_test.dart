// test/widgets/money/balance_hero_card_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/balance_hero_card.dart';

void main() {
  testWidgets('renders balance, income, and expense', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: BalanceHeroCard(balance: 1250.5, income: 3000, expense: 1749.5),
      ),
    ));
    // The balance counts up from 0, so let that animation finish first.
    await tester.pumpAndSettle();
    expect(find.text('1,250'), findsOneWidget);
    expect(find.text('.50'), findsOneWidget);
    expect(find.text('+\$ 3,000'), findsOneWidget);
    expect(find.text('−\$ 1,749.50'), findsOneWidget);
  });
}
