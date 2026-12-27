import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/main.dart' show generateRoute;
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/screens/edit_transaction.dart';
import 'package:expense_tracker/screens/main_shell.dart';
import 'package:expense_tracker/screens/transfer_sheet.dart';
import 'package:expense_tracker/screens/wallets_screen.dart';
import 'package:expense_tracker/screens/splash_screen.dart';

Widget _pageOf(BuildContext context, RouteSettings settings) {
  final route = generateRoute(settings)! as PageRouteBuilder<dynamic>;
  return route.pageBuilder(
      context, kAlwaysCompleteAnimation, kAlwaysCompleteAnimation);
}

void main() {
  final tx = TransactionModel(
    id: 't1',
    userId: 'u',
    title: 'Lunch',
    amount: 5,
    type: 'expense',
    category: 'Food',
    date: DateTime(2026, 9, 1),
  );

  testWidgets(
      '/edit_transaction opens the edit screen for the given transaction (not the splash)',
      (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    final page =
        _pageOf(ctx, RouteSettings(name: '/edit_transaction', arguments: tx));
    expect(page, isA<EditTransactionScreen>());
    expect((page as EditTransactionScreen).transaction.id, 't1');
  });

  testWidgets('/edit_transaction without a transaction falls back to Home',
      (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    expect(_pageOf(ctx, const RouteSettings(name: '/edit_transaction')),
        isA<MainShell>());
  });

  testWidgets('unknown routes fall back to the splash', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    expect(_pageOf(ctx, const RouteSettings(name: '/nope')),
        isA<CostlySplashScreen>());
  });

  // `initialRoute: '/splash_screen'` makes Flutter ask for '/' first; when that
  // fell back to the splash, a hidden second one read everything again.
  test('/ is no page of its own, so the app starts with one splash', () {
    expect(generateRoute(const RouteSettings(name: '/')), isNull);
  });

  testWidgets('the splash stands still under the next page', (tester) async {
    final route = generateRoute(const RouteSettings(name: '/splash_screen'))!
        as PageRouteBuilder<dynamic>;
    const key = Key('page');
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => route.transitionsBuilder(
                context,
                kAlwaysCompleteAnimation,
                kAlwaysCompleteAnimation,
                const SizedBox.expand(key: key)))));
    expect(tester.getTopLeft(find.byKey(key)), Offset.zero);
  });

  testWidgets('the four tab routes open the shell on their tab',
      (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    const tabs = {
      '/home_dashboard': 0,
      '/transactions_history': 1,
      '/analytics': 2,
      '/profile': 3,
    };
    for (final MapEntry(key: name, value: index) in tabs.entries) {
      final page = _pageOf(ctx, RouteSettings(name: name));
      expect(page, isA<MainShell>(), reason: name);
      expect((page as MainShell).initialIndex, index, reason: name);
    }
  });

  testWidgets('/transfer opens the transfer sheet', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    expect(_pageOf(ctx, const RouteSettings(name: '/transfer')),
        isA<TransferSheet>());
  });

  // The add sheet reads its SMS draft from ModalRoute settings; a route
  // built without them dropped it, so Add from SMS opened an empty form.
  test('every route keeps its name and arguments', () {
    const names = [
      '/add_expense',
      '/add_income',
      '/transfer',
      '/edit_transaction',
      '/home_dashboard',
      '/setup',
      '/sms_inbox',
      '/debts',
      '/nope',
    ];
    for (final name in names) {
      final arg = name == '/debts' ? 'paylater' : tx;
      final route = generateRoute(RouteSettings(name: name, arguments: arg))!;
      expect(route.settings.name, name, reason: name);
      expect(route.settings.arguments, same(arg), reason: name);
    }
  });

  testWidgets('/wallets opens the wallets screen', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    expect(_pageOf(ctx, const RouteSettings(name: '/wallets')),
        isA<WalletsScreen>());
  });
}
