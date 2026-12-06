import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/utils/wallet_balance.dart';
import 'package:flutter_test/flutter_test.dart';

class _Fake extends TransactionService {
  _Fake(this.rows);
  List<TransactionModel> rows;
  Object? failWith;

  @override
  Future<List<TransactionModel>> getTransactions(String userId) async {
    final error = failWith;
    if (error != null) throw error;
    return List.of(rows);
  }
}

TransactionModel _t(String id, String type, String cat, double amt, DateTime d,
        {String? wallet, String? to}) =>
    TransactionModel(
      id: id,
      userId: 'u',
      title: id,
      amount: amt,
      type: type,
      category: cat,
      date: d,
      walletId: wallet,
      toWalletId: to,
    );

void main() {
  group('a failed load is not an empty account', () {
    test('clear() waits for a fetch before it counts as loaded', () {
      final p = TransactionProvider(service: _Fake([]))..clear();
      expect(p.hasLoaded, isFalse);
    });

    test('clear() then a failed refetch reports loadFailed, not "loaded"',
        () async {
      final service = _Fake([]);
      final p = TransactionProvider(service: service)..clear();
      service.failWith = Exception('disk');

      await p.fetchTransactions('u');

      expect(p.hasLoaded, isFalse);
      expect(p.loadFailed, isTrue);
      expect(p.error, isNotNull);
    });

    test('a successful retry clears the failure', () async {
      final service = _Fake([])..failWith = Exception('disk');
      final p = TransactionProvider(service: service);
      await p.fetchTransactions('u');
      service.failWith = null;

      await p.fetchTransactions('u');

      expect(p.loadFailed, isFalse);
      expect(p.hasLoaded, isTrue);
    });

    test('a failed refetch after a good load keeps the rows and no failure',
        () async {
      final service = _Fake([_t('a', 'expense', 'Food', 5, DateTime.now())]);
      final p = TransactionProvider(service: service);
      await p.fetchTransactions('u');
      service.failWith = Exception('disk');

      await p.fetchTransactions('u');

      expect(p.loadFailed, isFalse);
      expect(p.allTransactions, hasLength(1));
    });
  });

  group('category trends', () {
    test('include a category that only has spending in earlier months',
        () async {
      final now = DateTime(2026, 9, 15);
      final p = TransactionProvider(
          service: _Fake([
            _t('a', 'expense', 'Food', 10, DateTime(2026, 9, 2)),
            _t('b', 'expense', 'Travel', 40, DateTime(2026, 7, 2)),
          ]),
          clock: () => now);
      await p.fetchTransactions('u');

      final trends = p.categoryTrends;

      expect(trends['Travel'], [0, 0, 0, 40, 0, 0]);
      expect(trends['Food']!.last, 10);
    });
  });

  group('month rollover', () {
    test('a user on the current month follows the calendar', () async {
      var now = DateTime(2026, 8, 31, 23);
      final p = TransactionProvider(service: _Fake([]), clock: () => now);
      expect(p.selectedMonth, DateTime(2026, 8));

      now = DateTime(2026, 9, 1, 8);
      await p.fetchTransactions('u');

      expect(p.selectedMonth, DateTime(2026, 9));
      expect(p.isViewingCurrentMonth, isTrue);
    });

    test('a user looking at an older month stays there', () async {
      var now = DateTime(2026, 8, 31);
      final p = TransactionProvider(service: _Fake([]), clock: () => now);
      p.goToPreviousMonth();

      now = DateTime(2026, 9, 1);
      p.syncToCurrentMonth();

      expect(p.selectedMonth, DateTime(2026, 7));
    });

    test('syncToCurrentMonth moves a stale current month and notifies', () {
      var now = DateTime(2026, 8, 20);
      final p = TransactionProvider(service: _Fake([]), clock: () => now);
      var notified = 0;
      p.addListener(() => notified++);

      now = DateTime(2026, 9, 2);
      p.syncToCurrentMonth();
      p.syncToCurrentMonth();

      expect(p.selectedMonth, DateTime(2026, 9));
      expect(notified, 1);
    });
  });

  group('like-for-like previous month', () {
    final rows = [
      _t('a', 'expense', 'Food', 100, DateTime(2026, 8, 3)),
      _t('b', 'expense', 'Food', 100, DateTime(2026, 8, 5)),
      _t('c', 'expense', 'Food', 800, DateTime(2026, 8, 20)),
      _t('d', 'income', 'Pay', 500, DateTime(2026, 8, 4)),
      _t('e', 'income', 'Pay', 500, DateTime(2026, 8, 25)),
    ];

    test('on the 6th compares with the first 6 days of last month', () async {
      final p = TransactionProvider(
          service: _Fake(rows), clock: () => DateTime(2026, 9, 6));
      await p.fetchTransactions('u');

      expect(p.previousMonthTotal('expense'), 200);
      expect(p.previousMonthTotal('income'), 500);
    });

    test('a past month is compared against all of the month before', () async {
      final p = TransactionProvider(
          service: _Fake(rows), clock: () => DateTime(2026, 10, 6));
      await p.fetchTransactions('u');
      p.goToPreviousMonth(); // September

      expect(p.previousMonthTotal('expense'), 1000);
    });

    test('day 31 against a 30-day month takes the whole month', () async {
      final p = TransactionProvider(
          service: _Fake([
            _t('a', 'expense', 'Food', 30, DateTime(2026, 4, 30, 23)),
          ]),
          clock: () => DateTime(2026, 5, 31));
      await p.fetchTransactions('u');

      expect(p.previousMonthTotal('expense'), 30);
    });
  });

  group('derived caches', () {
    test('allTransactions is one read-only view per version', () async {
      final p = TransactionProvider(
          service: _Fake([_t('a', 'expense', 'Food', 5, DateTime.now())]));
      await p.fetchTransactions('u');

      expect(identical(p.allTransactions, p.allTransactions), isTrue);
      expect(
          () =>
              p.allTransactions.add(_t('x', 'expense', 'x', 1, DateTime.now())),
          throwsUnsupportedError);
    });

    test('balanceSeries is reused until the data changes', () async {
      final p = TransactionProvider(
          service: _Fake([_t('a', 'income', 'Pay', 5, DateTime.now())]));
      await p.fetchTransactions('u');

      final first = p.balanceSeries(const Duration(days: 30));
      expect(
          identical(first, p.balanceSeries(const Duration(days: 30))), isTrue);
      expect(
          identical(first, p.balanceSeries(const Duration(days: 7))), isFalse);

      await p.fetchTransactions('u');
      expect(
          identical(first, p.balanceSeries(const Duration(days: 30))), isFalse);
    });

    test('balanceChangePercent is reused until the data changes', () async {
      final p = TransactionProvider(
          service: _Fake([
        _t('a', 'income', 'Pay', 100,
            DateTime.now().subtract(const Duration(days: 60))),
        _t('b', 'income', 'Pay', 50, DateTime.now()),
      ]));
      await p.fetchTransactions('u');

      expect(p.balanceChangePercent(const Duration(days: 30)), 50);
      expect(p.balanceChangePercent(const Duration(days: 30)), 50);
    });
  });

  group('walletBalances', () {
    final wallets = [
      WalletModel(
          id: 'main',
          userId: 'u',
          name: 'Main',
          isDefault: true,
          openingBalance: 100,
          createdAt: DateTime(2026)),
      WalletModel(
          id: 'bank',
          userId: 'u',
          name: 'Bank',
          openingBalance: 0,
          createdAt: DateTime(2026)),
    ];
    final txs = [
      _t('a', 'income', 'Pay', 1000, DateTime(2026, 9, 1), wallet: 'bank'),
      _t('b', 'expense', 'Food', 300, DateTime(2026, 9, 2)), // default
      _t('c', 'transfer', 'Transfer', 200, DateTime(2026, 9, 3),
          wallet: 'bank', to: 'main'),
      _t('d', 'expense', 'Food', 9, DateTime(2026, 9, 3), wallet: 'gone'),
    ];

    test('matches walletBalance for every wallet in one pass', () {
      final all = walletBalances(wallets, txs);

      for (final w in wallets) {
        expect(
            all[w.id],
            walletBalance(
                walletId: w.id,
                isDefault: w.isDefault,
                openingBalance: w.openingBalance,
                txs: txs));
      }
      expect(all['main'], 100 - 300 + 200);
      expect(all['bank'], 1000 - 200);
      expect(all.containsKey('gone'), isFalse);
    });
  });
}
