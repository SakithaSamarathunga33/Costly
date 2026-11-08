// test/widgets/money/balance_hero_card_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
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

  for (final hidden in [false, true]) {
    testWidgets(
        'light card sits on the wash with no white text '
        '(hidden: $hidden)', (tester) async {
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
            hidden: hidden,
            onToggleHidden: () {},
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final card = tester
          .widgetList<Container>(find.descendant(
              of: find.byType(BalanceHeroCard),
              matching: find.byType(Container)))
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .first;
      expect(card.gradient, AppColors.light().washGradient);
      // The selected axis tag keeps white on solid purple; any other white
      // text would vanish on the light wash.
      final whites = tester
          .widgetList<Text>(find.descendant(
              of: find.byType(BalanceHeroCard), matching: find.byType(Text)))
          .where((t) => t.style?.color == Colors.white)
          .map((t) => t.data)
          .toList();
      expect(whites.length, lessThanOrEqualTo(1), reason: '$whites');
    });
  }

  testWidgets('the trend chip sits on the card surface so its text reads AA',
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
    await tester.pumpAndSettle();
    final chip = tester
        .widgetList<Container>(find.ancestor(
            of: find.text('+8.4%'), matching: find.byType(Container)))
        .first
        .decoration! as BoxDecoration;
    expect(chip.color, AppColors.light().surface);
  });
}
