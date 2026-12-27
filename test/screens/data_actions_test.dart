import 'package:expense_tracker/providers/bank_provider.dart';
import 'dart:io';

import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/debt_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/providers/savings_goal_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/data_actions.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/local_photos.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory root;
  final transactions = TransactionService();

  Future<void> seed() async {
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
    root = await Directory.systemTemp.createTemp('costly_actions_test');
    LocalPhotos.useRoot(root);
    await transactions.addTransaction(
      userId: kLocalUserId,
      title: 'Tea',
      amount: 1,
      type: 'expense',
      category: 'Food',
      date: DateTime(2026),
    );
  }

  Future<int> rowCount(WidgetTester tester) async {
    final rows =
        await tester.runAsync(() => transactions.getTransactions(kLocalUserId));
    return rows?.length ?? -1;
  }

  /// Real time for the database, then a frame, until [done] or the limit.
  Future<void> waitFor(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> openEraseSheet(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(seed);
    addTearDown(() => root.delete(recursive: true));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => TransactionProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ChangeNotifierProvider(create: (_) => DebtProvider()),
        ChangeNotifierProvider(create: (_) => SavingsGoalProvider()),
        ChangeNotifierProvider(create: (_) => RecurringTransactionProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider(create: (_) => BankProvider()),
        ChangeNotifierProvider(
            create: (_) => SmsInboxProvider(supported: false)),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => eraseAllData(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// Toasts leave a timer running; let it finish before the test ends.
  Future<void> drainToast(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 6));

  testWidgets('the wrong word erases nothing', (tester) async {
    await openEraseSheet(tester);

    await tester.enterText(find.byType(TextField), 'nope');
    await tester.tap(find.text('Erase'));
    await waitFor(
        tester, () => find.text('Nothing was erased').evaluate().isNotEmpty);

    expect(find.text('Nothing was erased'), findsOneWidget);
    expect(await rowCount(tester), 1);
    await drainToast(tester);
  });

  testWidgets('cancelling erases nothing', (tester) async {
    await openEraseSheet(tester);

    await tester.enterText(find.byType(TextField), kEraseConfirmWord);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(await rowCount(tester), 1);
  });

  testWidgets('the right word erases every record', (tester) async {
    await openEraseSheet(tester);

    await tester.enterText(find.byType(TextField), 'erase');
    await tester.tap(find.text('Erase'));
    await waitFor(
        tester, () => find.text('All data erased').evaluate().isNotEmpty);

    expect(await rowCount(tester), 0);
    await drainToast(tester);
  });
}
