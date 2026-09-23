import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/main.dart' show generateRoute;
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/screens/edit_transaction.dart';
import 'package:expense_tracker/screens/home_dashboard.dart';
import 'package:expense_tracker/screens/splash_screen.dart';

Widget _pageOf(BuildContext context, RouteSettings settings) {
  final route = generateRoute(settings)! as PageRouteBuilder<dynamic>;
  return route.pageBuilder(context, kAlwaysCompleteAnimation, kAlwaysCompleteAnimation);
}

void main() {
  final tx = TransactionModel(
    id: 't1', userId: 'u', title: 'Lunch', amount: 5, type: 'expense', category: 'Food', date: DateTime(2026, 9, 1),
  );

  testWidgets('/edit_transaction opens the edit screen for the given transaction (not the splash)', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    final page = _pageOf(ctx, RouteSettings(name: '/edit_transaction', arguments: tx));
    expect(page, isA<EditTransactionScreen>());
    expect((page as EditTransactionScreen).transaction.id, 't1');
  });

  testWidgets('/edit_transaction without a transaction falls back to Home', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    expect(_pageOf(ctx, const RouteSettings(name: '/edit_transaction')), isA<HomeDashboard>());
  });

  testWidgets('unknown routes fall back to the splash', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    expect(_pageOf(ctx, const RouteSettings(name: '/nope')), isA<CostlySplashScreen>());
  });
}
