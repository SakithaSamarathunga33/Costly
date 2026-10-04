import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/glass_bottom_nav.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/money/balance_hero_card.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:expense_tracker/widgets/money/stat_card.dart';
import 'package:expense_tracker/widgets/money/transaction_tile.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Key widgets at the 2.0x text-scale ceiling (main.dart), light and dark, on a
/// 360dp-wide phone. Any RenderFlex overflow fails the test.
void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    Future<void> pump(WidgetTester tester, Widget Function() body) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
        theme: dark ? AppTheme.dark : AppTheme.light,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 2.0, maxScaleFactor: 2.0, child: child!),
        home: Scaffold(body: SafeArea(child: body())),
      ));
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    }

    testWidgets('hero card at 2x ($mode)', (tester) async {
      await pump(
        tester,
        () => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: BalanceHeroCard(
            balance: 1234567.89,
            series: const [800, 900, 1100, 1250.5],
            period: BalancePeriod.month,
            onPeriodChanged: (_) {},
            changePercent: 8.4,
            changeCaption: 'over 3 months',
            currencySymbol: 'Rs',
          ),
        ),
      );
    });

    testWidgets('stat cards at 2x ($mode)', (tester) async {
      await pump(
        tester,
        () => Builder(builder: (context) {
          final colors = context.colors;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: StatCard(
                      label: 'Income',
                      amount: 1234567.5,
                      currencySymbol: 'Rs',
                      tone: colors.income,
                      icon: Symbols.south_west_rounded,
                      deltaPercent: 12.5,
                      deltaCaption: 'vs Sep',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: 'Expenses',
                      amount: 987654.25,
                      currencySymbol: 'Rs',
                      tone: colors.expense,
                      icon: Symbols.north_east_rounded,
                      deltaPercent: -3.2,
                      deltaCaption: 'vs Sep',
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      );
    });

    testWidgets('nav pill at 2x ($mode)', (tester) async {
      await pump(
        tester,
        () => Stack(
            children: [GlassBottomNav(currentIndex: 2, onSelect: (_) {})]),
      );
    });

    testWidgets('keypad and amount at 2x ($mode)', (tester) async {
      final controller = TextEditingController(text: '1234567.50');
      addTearDown(controller.dispose);
      await pump(
        tester,
        () => SingleChildScrollView(
          child: Column(children: [
            AmountInput(
                controller: controller,
                currencySymbol: 'Rs',
                type: MoneyType.expense),
            AmountKeypad(controller: controller),
          ]),
        ),
      );
    });

    testWidgets('transaction tile at 2x ($mode)', (tester) async {
      await pump(
        tester,
        () => const SingleChildScrollView(
          child: Column(children: [
            TransactionTile(
              title: 'Groceries at the neighbourhood market',
              subtitle: 'Food & Dining · Main wallet · Today',
              amount: 1234567.5,
              type: MoneyType.expense,
              icon: Symbols.fastfood_rounded,
              iconColor: Colors.orange,
              tags: ['weekly', 'family'],
              split: true,
              hasReceipt: true,
            ),
            TransactionTile(
              title: 'Salary',
              subtitle: 'Income · Today',
              amount: 250000,
              type: MoneyType.income,
              icon: Symbols.payments_rounded,
              iconColor: Colors.green,
            ),
          ]),
        ),
      );
    });
  }
}
