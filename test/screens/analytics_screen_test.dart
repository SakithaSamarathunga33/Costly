import 'package:expense_tracker/widgets/charts/sparkline.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/screens/analytics.dart';
import 'package:expense_tracker/screens/category_transactions_screen.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/layout/aurora_backdrop.dart';
import 'package:expense_tracker/widgets/money/where_it_went.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers_top_fade.dart';

class _FakeTx extends TransactionService {
  var _next = 0;
  @override
  Future<TransactionModel> addTransaction({
    required String userId,
    required String title,
    required double amount,
    required String type,
    required String category,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
    String? splitId,
    String? walletId,
    String? toWalletId,
  }) async =>
      TransactionModel(
        id: 't${_next++}',
        userId: userId,
        title: title,
        amount: amount,
        type: type,
        category: category,
        date: date,
      );
}

void main() {
  late TransactionProvider tx;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tx = TransactionProvider(service: _FakeTx());
    final now = DateTime.now();
    await tx.addIncome(
        userId: 'u1',
        title: 'Pay',
        amount: 1000,
        category: 'Salary',
        date: now);
    await tx.addExpense(
        userId: 'u1', title: 'Tea', amount: 50, category: 'Food', date: now);
    await tx.addExpense(
        userId: 'u1', title: 'Lunch', amount: 150, category: 'Food', date: now);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pump(WidgetTester tester,
      {EdgeInsets padding = EdgeInsets.zero,
      void Function(RouteSettings)? onPush}) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: tx),
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: MediaQuery(
          data: MediaQueryData(size: const Size(390, 844), padding: padding),
          child: const AnalyticsScreen(),
        ),
        onGenerateRoute: (settings) {
          onPush?.call(settings);
          return MaterialPageRoute(
              builder: (_) => const Scaffold(body: Text('pushed')));
        },
      ),
    ));
    await settle(tester);
  }

  testWidgets('the header sits on the aurora with the date-range pill',
      (tester) async {
    await pump(tester, padding: const EdgeInsets.only(top: 48));

    expect(find.byType(AuroraHero), findsOneWidget);
    expect(find.text('Analytics'), findsOneWidget);
    expect(find.text('This month'), findsOneWidget);
    final month = DateFormat('MMMM yyyy').format(tx.selectedMonth);
    expect(find.bySemanticsLabel('Date range: $month'), findsOneWidget);
    // Drawn under the status bar, but the title starts below it.
    expect(
        tester.getRect(find.text('Analytics')).top, greaterThanOrEqualTo(48));
    // The tab toggle opens the sheet, below the hero.
    expect(tester.getRect(find.text('Expenses')).top,
        greaterThan(tester.getRect(find.byType(AuroraHero)).bottom - 40));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the page fades out behind the clock once scrolled',
      (tester) async {
    await pump(tester, padding: const EdgeInsets.only(top: 48));
    expect(fadeAlpha(tester), 0);
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(40);
    await tester.pump();
    expect(fadeAlpha(tester), 1);
  });

  testWidgets(
      'Expenses: the total and its stars in the sky, then Where it went',
      (tester) async {
    await pump(tester);
    // The total's caption names the period, as on the board.
    expect(find.text('This month'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(AuroraHero), matching: find.byType(Sparkline)),
        findsOneWidget);
    expect(tester.widget<Sparkline>(find.byType(Sparkline)).stars, isTrue);
    expect(find.text('Where it went'), findsOneWidget);
    expect(find.byType(CategoryBar), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scrubbing the trend shows that month, release restores it',
      (tester) async {
    // The figure's own label (it merges into a larger node when read out).
    Finder figure(String label) => find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == label);
    await pump(tester);
    final chart = tester.getRect(find.byType(Sparkline));
    final sel = tx.selectedMonth;
    final g = await tester.startGesture(chart.centerLeft + const Offset(2, 0));
    // Past the drag threshold, still nearest the first of six points.
    await g.moveBy(const Offset(20, 0));
    await tester.pump();
    // The oldest of the six months: nothing spent, named in the caption.
    expect(
        find.text(
            DateFormat('MMMM yyyy').format(DateTime(sel.year, sel.month - 5))),
        findsOneWidget);
    expect(figure(r'$ 0'), findsOneWidget);
    expect(find.text('This month'), findsNothing);

    await g.up();
    await tester.pump();
    expect(find.text('This month'), findsOneWidget);
    expect(figure(r'minus $ 200'), findsOneWidget);
  });

  testWidgets('a row shows its share when percentages are on', (tester) async {
    await pump(tester);
    expect(find.text('100%'), findsNothing);
    await tester.tap(find.text('Show %'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('category rows open in place', (tester) async {
    await pump(tester);

    await tester.scrollUntilVisible(find.text('Food').last, 200);
    await settle(tester);
    expect(find.text('2 transactions'), findsNothing);

    await tester.tap(find.text('Food').last);
    await settle(tester);

    expect(find.text('2 transactions'), findsOneWidget);
    expect(find.text('Lunch'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an open row with more than three offers the full list',
      (tester) async {
    final now = DateTime.now();
    for (final t in ['Dinner', 'Snacks']) {
      await tx.addExpense(
          userId: 'u1', title: t, amount: 20, category: 'Food', date: now);
    }
    RouteSettings? pushed;
    await pump(tester, onPush: (s) => pushed = s);

    await tester.scrollUntilVisible(find.text('Food').last, 200);
    await settle(tester);
    await tester.tap(find.text('Food').last);
    await settle(tester);
    await tester.scrollUntilVisible(find.text('See all 4 transactions'), 200);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
    await settle(tester);
    await tester.tap(find.text('See all 4 transactions'));
    await settle(tester);

    expect(pushed?.name, '/category_transactions');
    final args = pushed?.arguments as CategoryTransactionsArgs;
    expect(args.category, 'Food');
    expect(args.type, 'expense');
    expect(args.period, 'This month');
  });

  testWidgets('three or fewer are all shown already, so no link',
      (tester) async {
    await pump(tester);
    await tester.scrollUntilVisible(find.text('Food').last, 200);
    await settle(tester);
    await tester.tap(find.text('Food').last);
    await settle(tester);
    expect(find.textContaining('See all'), findsNothing);
  });

  testWidgets('Income tab shows its total, the bars and sources',
      (tester) async {
    await pump(tester);

    await tester.tap(find.text('Income'));
    await settle(tester);

    expect(find.text('Where it came from'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Income vs expenses'), 200);
    expect(find.text('Income vs expenses'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Trends card opens its category on the Expenses tab',
      (tester) async {
    await pump(tester);

    await tester.tap(find.text('Trends'));
    await settle(tester);
    expect(find.text('Six months, category by category'), findsOneWidget);

    await tester.tap(find.text('Food'));
    await settle(tester);

    expect(find.text('Where it went'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('2 transactions'), 200);
    expect(find.text('2 transactions'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'the trend compares this month so far with the same days of '
      'last month', (tester) async {
    tx = TransactionProvider(
        service: _FakeTx(), clock: () => DateTime(2026, 9, 6));
    for (final (title, amount, date) in [
      ('Rent share', 100.0, DateTime(2026, 9, 2)),
      ('Early Aug', 100.0, DateTime(2026, 8, 3)),
      ('Late Aug', 800.0, DateTime(2026, 8, 20)),
    ]) {
      await tx.addExpense(
          userId: 'u1',
          title: title,
          amount: amount,
          category: 'Food',
          date: date);
    }

    await pump(tester);

    expect(find.text('+0.0% from last month'), findsOneWidget,
        reason: '100 so far vs 100 over days 1-6, not vs the whole 900');
  });

  testWidgets('opening the date range picker never asserts', (tester) async {
    await pump(tester);

    await tester
        .tap(find.text(DateFormat('MMMM yyyy').format(tx.selectedMonth)));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
  });
}
