import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/screens/category_transactions_screen.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    final month = DateTime(now.year, now.month);
    // Six Food expenses this month, oldest first, plus noise.
    for (var i = 0; i < 6; i++) {
      await tx.addExpense(
          userId: 'u1',
          title: 'Food $i',
          amount: 10.0 + i,
          category: 'Food',
          date: month.add(Duration(hours: i)));
    }
    await tx.addExpense(
        userId: 'u1',
        title: 'Old lunch',
        amount: 99,
        category: 'Food',
        date: DateTime(now.year, now.month - 1, 15));
    await tx.addExpense(
        userId: 'u1',
        title: 'Bus',
        amount: 5,
        category: 'Transport',
        date: now);
  });

  Future<void> pump(WidgetTester tester,
      {void Function(RouteSettings)? onPush}) async {
    await tester.binding.setSurfaceSize(const Size(390, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: tx),
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const CategoryTransactionsScreen(
          args: CategoryTransactionsArgs(
              category: 'Food', type: 'expense', period: 'This month'),
        ),
        onGenerateRoute: (settings) {
          onPush?.call(settings);
          return MaterialPageRoute(
              builder: (_) => const Scaffold(body: Text('pushed')));
        },
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('lists every one of the category in the period, newest first',
      (tester) async {
    await pump(tester);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('This month · 6 transactions'), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      expect(find.text('Food $i'), findsOneWidget);
    }
    expect(find.text('Old lunch'), findsNothing);
    expect(find.text('Bus'), findsNothing);
    expect(tester.getTopLeft(find.text('Food 5')).dy,
        lessThan(tester.getTopLeft(find.text('Food 0')).dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a row opens the transaction to edit', (tester) async {
    RouteSettings? pushed;
    await pump(tester, onPush: (s) => pushed = s);
    await tester.tap(find.text('Food 3'));
    await tester.pumpAndSettle();
    expect(pushed?.name, '/edit_transaction');
    expect((pushed?.arguments as TransactionModel).title, 'Food 3');
  });
}
