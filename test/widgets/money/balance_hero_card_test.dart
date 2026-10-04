// test/widgets/money/balance_hero_card_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/balance_hero_card.dart';

void main() {
  testWidgets('renders the balance, the trend chip and the period dropdown',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: BalanceHeroCard(
          balance: 1250.5,
          series: const [800, 900, 1100, 1250.5],
          period: BalancePeriod.month,
          onPeriodChanged: (_) {},
          changePercent: 8.4,
          currencySymbol: '\$',
        ),
      ),
    ));
    // The balance counts up from 0, so let that animation finish first.
    await tester.pumpAndSettle();
    expect(find.text('1,250'), findsOneWidget);
    expect(find.text('.50'), findsOneWidget);
    expect(find.text('+8.4%'), findsOneWidget);
    expect(find.text('This Month'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
  });
}
