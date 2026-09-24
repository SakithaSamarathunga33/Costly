import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/auth_provider.dart';
import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/debt_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/providers/savings_goal_provider.dart';
import 'package:expense_tracker/providers/theme_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/screens/edit_transaction.dart';
import 'package:expense_tracker/screens/transactions_history.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/split.dart';

/// In-memory writes: splits get ids p0, p1, p2 and a shared splitId.
class _FakeService extends TransactionService {
  final deleted = <String>[];
  var _next = 0;

  @override
  Future<List<TransactionModel>> addSplitTransactions({
    required String userId,
    required String title,
    required List<SplitPart> parts,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
    String? walletId,
  }) async =>
      [
        for (final p in parts)
          TransactionModel(
            id: 'p${_next++}',
            userId: userId,
            title: title,
            amount: p.amount,
            type: 'expense',
            category: p.category,
            date: date,
            splitId: 'bill',
          ),
      ];

  @override
  Future<void> deleteTransactions(List<String> transactionIds) async =>
      deleted.addAll(transactionIds);
}

Future<(TransactionProvider, _FakeService)> _seeded() async {
  final service = _FakeService();
  final tx = TransactionProvider(service: service);
  await tx.addSplitExpense(
    userId: 'u1',
    title: 'Keells',
    parts: const [
      SplitPart('Food', 3000),
      SplitPart('Bills', 1500),
      SplitPart('Shopping', 500),
    ],
    date: DateTime.now(),
  );
  return (tx, service);
}

Widget _app(TransactionProvider tx, Widget home) => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider.value(value: tx),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ChangeNotifierProvider(create: (_) => RecurringTransactionProvider()),
        ChangeNotifierProvider(create: (_) => SavingsGoalProvider()),
        ChangeNotifierProvider(create: (_) => DebtProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
      ],
      child: MaterialApp(theme: AppTheme.dark, home: home),
    );

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    setupFirebaseCoreMocks();
    SharedPreferences.setMockInitialValues({});
    await Firebase.initializeApp();
  });

  testWidgets(
      '"Whole bill" on a swiped part that is not first deletes every part',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final (tx, service) = await _seeded();
    // Swipe whichever part the list does not hold first.
    final target = tx.splitParts('bill').last;

    await tester.pumpWidget(_app(tx, const TransactionsHistoryScreen()));
    await _settle(tester);

    await tester.drag(find.textContaining('${target.category} ·').first,
        const Offset(-600, 0));
    await _settle(tester);
    await tester.tap(find.text('Whole bill (3 parts)'));
    await _settle(tester);

    expect(service.deleted, unorderedEquals(['p0', 'p1', 'p2']));
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a split part cannot be switched to income in the edit sheet',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final (tx, _) = await _seeded();

    await tester.pumpWidget(_app(
        tx, EditTransactionScreen(transaction: tx.splitParts('bill').first)));
    await _settle(tester);

    expect(find.text('Income'), findsNothing);
  });
}
