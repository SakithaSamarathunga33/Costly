import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/debt_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/providers/savings_goal_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/providers/theme_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/home_dashboard.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Rows extends TransactionService {
  Object? failWith;
  List<TransactionModel> rows = [];

  @override
  Future<List<TransactionModel>> getTransactions(String userId) async {
    final error = failWith;
    if (error != null) throw error;
    return List.of(rows);
  }
}

class _Recurring extends RecurringTransactionProvider {
  _Recurring(this.booked, {this.failure});
  final List<TransactionModel> booked;
  final String? failure;

  @override
  String? get error => failure;

  @override
  Future<int> fetchAndProcess(String userId) async {
    lastBooked = booked;
    return booked.length;
  }
}

TransactionModel _row(String id, DateTime date) => TransactionModel(
      id: id,
      userId: 'u',
      title: id,
      amount: 10,
      type: 'expense',
      category: 'Bills',
      date: date,
    );

void main() {
  group('Home boot order', () {
    test('the monthly report runs after recurring rows are merged', () async {
      final service = _Rows();
      final tx = TransactionProvider(service: service);
      await tx.fetchTransactions('u');
      var seenAtReport = -1;

      await runHomeBoot(
        load: Future<void>.value(),
        recurring: _Recurring([_row('rent', DateTime(2026, 8, 30))]),
        transactions: tx,
        userId: 'u',
        report: (rows) async => seenAtReport = rows.length,
        onRecurringError: (_) {},
      );

      expect(seenAtReport, 1);
    });

    test('a recurring bill that failed to book is reported', () async {
      final tx = TransactionProvider(service: _Rows());
      final messages = <String>[];

      await runHomeBoot(
        load: Future<void>.value(),
        recurring: _Recurring([], failure: "Couldn't book recurring"),
        transactions: tx,
        userId: 'u',
        report: (_) async {},
        onRecurringError: messages.add,
      );

      expect(messages, ["Couldn't book recurring"]);
    });

    test('a report that throws does not break the boot', () async {
      final tx = TransactionProvider(service: _Rows());

      await runHomeBoot(
        load: Future<void>.value(),
        recurring: _Recurring([]),
        transactions: tx,
        userId: 'u',
        report: (_) async => throw Exception('no permission'),
        onRecurringError: (_) {},
      );
    });
  });

  group('Home when the transactions could not load', () {
    setUpAll(() => SharedPreferences.setMockInitialValues({}));

    Future<void> pump(WidgetTester tester, TransactionProvider tx) async {
      await tester.binding.setSurfaceSize(const Size(390, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => ProfileProvider()),
          ChangeNotifierProvider.value(value: tx),
          ChangeNotifierProvider(create: (_) => CategoryProvider()),
          ChangeNotifierProvider(create: (_) => BudgetProvider()),
          ChangeNotifierProvider(create: (_) => RecurringTransactionProvider()),
          ChangeNotifierProvider(create: (_) => SavingsGoalProvider()),
          ChangeNotifierProvider(create: (_) => DebtProvider()),
          ChangeNotifierProvider(create: (_) => WalletProvider()),
          ChangeNotifierProvider(
              create: (_) => SmsInboxProvider(supported: false)),
        ],
        child: MaterialApp(theme: AppTheme.dark, home: const HomeDashboard()),
      ));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('shows Retry instead of "No transactions yet"', (tester) async {
      final service = _Rows()..failWith = Exception('disk');
      final tx = TransactionProvider(service: service);
      await tx.fetchTransactions('local');

      await pump(tester, tx);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('No transactions yet.'), findsNothing);
    });

    testWidgets('Retry fetches again and brings the list back', (tester) async {
      final service = _Rows()..failWith = Exception('disk');
      final tx = TransactionProvider(service: service);
      await tx.fetchTransactions('local');
      await pump(tester, tx);

      service.failWith = null;
      await tester.tap(find.text('Retry'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Retry'), findsNothing);
      expect(find.text('No transactions yet.'), findsOneWidget);
    });
  });
}
