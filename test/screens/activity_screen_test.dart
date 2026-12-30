import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/transactions_history.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/services/wallet_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/tappable.dart';
import 'package:expense_tracker/widgets/money/transaction_tile.dart';
import 'package:flutter/material.dart';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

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
        tags: tags,
        walletId: walletId,
        toWalletId: toWalletId,
      );
}

class _FakeWallets extends WalletService {
  final stored = <WalletModel>[];
  var _next = 0;
  @override
  Future<List<WalletModel>> getAll(String userId) async => List.of(stored);
  @override
  Future<WalletModel> add(WalletModel wallet) async {
    final w = wallet.copyWith(id: 'w${_next++}');
    stored.add(w);
    return w;
  }
}

void main() {
  late TransactionProvider tx;
  late WalletProvider w;

  setUp(() async {
    tx = TransactionProvider(service: _FakeTx());
    w = WalletProvider(service: _FakeWallets());
    await w.fetch('u1');
    await w.add(
        userId: 'u1',
        name: 'Cash',
        icon: 'payments',
        color: 1,
        openingBalance: 0);
    final now = DateTime.now();
    await tx.addIncome(
        userId: 'u1',
        title: 'Pay',
        amount: 1000,
        category: 'Salary',
        date: now);
    await tx.addExpense(
        userId: 'u1', title: 'Tea', amount: 50, category: 'Food', date: now);
    await tx.addTransfer(
        userId: 'u1',
        fromWalletId: w.defaultWallet.id,
        toWalletId: w.wallets.last.id,
        amount: 200,
        date: now);
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider.value(value: tx),
        ChangeNotifierProvider.value(value: w),
      ],
      child: MaterialApp(
          theme: AppTheme.dark, home: const TransactionsHistoryScreen()),
    ));
    await tester.pump(const Duration(seconds: 1));
  }

  Finder chip(String label) => find.widgetWithText(Tappable, label);

  testWidgets('In and Out show the month whatever type is shown',
      (tester) async {
    await pump(tester);
    expect(find.text('+\$ 1,000'), findsOneWidget);
    expect(find.text('−\$ 50'), findsOneWidget);

    await tester.tap(find.text('Transfers'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('+\$ 1,000'), findsOneWidget, reason: 'not zeroed');
    expect(find.text('−\$ 50'), findsOneWidget);
    expect(find.text('Tea'), findsNothing);
  });

  testWidgets('In shows only its type; tapping it again shows all',
      (tester) async {
    await pump(tester);
    await tester.tap(chip('In'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Pay'), findsOneWidget);
    expect(find.text('Tea'), findsNothing);
    expect(find.text('−\$ 50'), findsOneWidget, reason: 'Out keeps its total');
    expect(tester.getSemantics(chip('In')).flagsCollection.isSelected,
        Tristate.isTrue);

    await tester.tap(chip('In'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Tea'), findsOneWidget);
  });

  testWidgets('a day has a sentence-case header, straight on the page',
      (tester) async {
    await pump(tester);
    expect(find.text('Today'), findsOneWidget);
    expect(find.byType(DecoratedSliver), findsNothing);
  });

  testWidgets('a failed load shows Retry, not "No transactions yet"',
      (tester) async {
    final failing = TransactionProvider(service: _FailingFetch());
    await failing.fetchTransactions('u1');
    tx = failing;

    await pump(tester);

    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('No transactions yet.'), findsNothing);
  });

  testWidgets('the Filters button is plain while no filter is on',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);

    expect(find.bySemanticsLabel('Filters'), findsOneWidget);
    expect(find.bySemanticsLabel('Filters, active'), findsNothing);
    handle.dispose();
  });

  testWidgets('the Filters button says when filters are active',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider.value(value: tx),
        ChangeNotifierProvider.value(value: w),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        onGenerateRoute: (_) => MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/', arguments: 'Food'),
          builder: (_) => const TransactionsHistoryScreen(),
        ),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));

    expect(find.bySemanticsLabel('Filters, active'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the title is a header and the month pill is 44 tall',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);

    expect(tester.getSemantics(find.text('Activity')).flagsCollection.isHeader,
        isTrue);
    final pill = find
        .ancestor(
            of: find.text(DateFormat('MMMM yyyy').format(tx.selectedMonth)),
            matching: find.byType(Container))
        .first;
    expect(tester.getSize(pill).height, greaterThanOrEqualTo(44));
    handle.dispose();
  });

  group('scrolling and selecting', () {
    // Tags that only just fit beside the subtitle: a narrower row would wrap
    // them onto a new line and push everything below it down.
    Future<void> pumpLong(WidgetTester tester, {double inset = 40}) async {
      final now = DateTime.now();
      for (var i = 0; i < 25; i++) {
        await tx.addExpense(
            userId: 'u1',
            title: 'Row $i',
            amount: 100,
            category: 'Food',
            tags: ['family'],
            date: now);
      }
      await tester.binding.setSurfaceSize(const Size(390, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ProfileProvider()),
          ChangeNotifierProvider(create: (_) => CategoryProvider()),
          ChangeNotifierProvider.value(value: tx),
          ChangeNotifierProvider.value(value: w),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(padding: EdgeInsets.only(top: inset)),
              child: child!),
          home: const TransactionsHistoryScreen(),
        ),
      ));
      await tester.pump(const Duration(seconds: 1));
    }

    final list = find.byType(CustomScrollView);

    /// A row on screen, clear of the bar and the nav.
    Finder rowNear(WidgetTester tester, double y) {
      final rows = find.byType(TransactionTile);
      for (var i = 0; i < rows.evaluate().length; i++) {
        if ((tester.getCenter(rows.at(i)).dy - y).abs() < 50) {
          return find.text(tester.widget<TransactionTile>(rows.at(i)).title);
        }
      }
      throw StateError('no row near $y');
    }

    for (final scrolled in [0.0, 600.0]) {
      testWidgets('selecting keeps the row in place, scrolled $scrolled',
          (tester) async {
        await pumpLong(tester);
        await tester.drag(list, Offset(0, -scrolled));
        await tester.pump(const Duration(seconds: 1));
        final row = rowNear(tester, 450);
        final before = tester.getTopLeft(row);
        await tester.longPress(row);
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('1 selected'), findsOneWidget);
        expect(tester.getTopLeft(row), before);
        await tester.tap(find.byIcon(Symbols.close_rounded));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('1 selected'), findsNothing);
        expect(tester.getTopLeft(row), before);
      });
    }

    testWidgets('the title and search stay while the rows scroll',
        (tester) async {
      await pumpLong(tester);
      await tester.drag(list, const Offset(0, -600));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getTopLeft(find.text('Activity')).dy,
          inInclusiveRange(40, 104));
      await tester.tap(find.byIcon(Symbols.search_rounded));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
    });

    testWidgets('rows fade out behind the clock once scrolled', (tester) async {
      await pumpLong(tester);
      expect(fadeAlpha(tester), 0);
      await tester.drag(list, const Offset(0, -600));
      await tester.pump(const Duration(seconds: 1));
      expect(fadeAlpha(tester), 1);
    });

    testWidgets('the sky comes back when a filter shortens the list',
        (tester) async {
      await tx.addExpense(
          userId: 'u1',
          title: 'Solo',
          amount: 1,
          category: 'Food',
          tags: ['solo'],
          date: DateTime.now().add(const Duration(seconds: 1)));
      await pumpLong(tester);
      await tester.drag(list, const Offset(0, -220));
      await tester.pump(const Duration(seconds: 1));
      expect(fadeAlpha(tester), 1);
      await tester.tap(find.text('#solo'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(TransactionTile), findsOneWidget);
      expect(fadeAlpha(tester), 0);
    });

    testWidgets('a search typed further down shows its first results',
        (tester) async {
      await pumpLong(tester);
      await tester.drag(list, const Offset(0, -900));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byIcon(Symbols.search_rounded));
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(find.byType(TextField), 'row');
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(fadeAlpha(tester), 0);
      expect(find.text('25 results across all months').hitTestable(),
          findsOneWidget);
    });

    testWidgets('filters cannot change while selecting', (tester) async {
      await pumpLong(tester);
      await tester.longPress(rowNear(tester, 500));
      await tester.pump(const Duration(seconds: 1));
      expect(chip('Income').hitTestable(), findsNothing);
      // A tag on a row toggles the row; it does not filter.
      await tester.tap(find.text('#family').hitTestable().first);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Filtered by #family'), findsNothing);
      expect(find.text('2 selected'), findsOneWidget);
    });

    testWidgets('a row shown by focus or TalkBack lands below the bar',
        (tester) async {
      await pumpLong(tester);
      await tester.drag(list, const Offset(0, -600));
      await tester.pump(const Duration(seconds: 1));
      final rows = find.byType(TransactionTile, skipOffstage: false);
      await Scrollable.ensureVisible(tester.element(rows.first));
      await tester.pump();
      expect(tester.getTopLeft(rows.first).dy, greaterThanOrEqualTo(104));
    });
  });
}

class _FailingFetch extends TransactionService {
  @override
  Future<List<TransactionModel>> getTransactions(String userId) async =>
      throw Exception('disk');
}
