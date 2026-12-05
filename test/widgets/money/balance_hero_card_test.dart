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

  group('AuroraBalance', () {
    Future<void> pump(WidgetTester tester, {bool hidden = false}) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: AuroraBalance(
            balance: 286450,
            series: const [270000, 280000, 286450],
            period: BalancePeriod.month,
            onPeriodChanged: (_) {},
            income: 145000,
            expenses: 62380,
            changePercent: 4.2,
            currencySymbol: 'Rs',
            hidden: hidden,
            onToggleHidden: () {},
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('signs the income and expense chips and shows the change',
        (tester) async {
      await pump(tester);
      expect(find.text('+Rs 145,000'), findsOneWidget);
      expect(find.text('−Rs 62,380'), findsOneWidget);
      expect(find.textContaining('+4.2%'), findsOneWidget);
      expect(
          find.bySemanticsLabel('Total balance, Rs 286,450'), findsOneWidget);
    });

    testWidgets('hiding the balance masks the chips and the change too',
        (tester) async {
      await pump(tester, hidden: true);
      expect(find.textContaining('145,000'), findsNothing);
      expect(find.textContaining('62,380'), findsNothing);
      expect(find.textContaining('4.2%'), findsNothing);
      expect(find.bySemanticsLabel('Total balance, hidden'), findsOneWidget);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('a 7-digit balance fits a 360px phone at ${scale}x text',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
                size: const Size(360, 780),
                textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: AuroraBalance(
                  balance: 12345678.9,
                  series: const [1, 2, 3],
                  period: BalancePeriod.quarter,
                  onPeriodChanged: (_) {},
                  income: 1450000,
                  expenses: 6238000,
                  changePercent: -11.4,
                  currencySymbol: 'Rs',
                  onToggleHidden: () {},
                ),
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('+Rs 1,450,000'), findsOneWidget);
        expect(find.text('−Rs 6,238,000'), findsOneWidget);
      });
    }
  });
}
