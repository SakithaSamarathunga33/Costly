import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/services/transaction_service.dart';

class _Fake extends TransactionService {
  _Fake(this.seed);
  final List<TransactionModel> seed;
  var _n = 0;

  @override
  Future<List<TransactionModel>> getTransactions(String userId) async =>
      List.of(seed);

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
        id: 'n${_n++}',
        userId: userId,
        title: title,
        amount: amount,
        type: type,
        category: category,
        date: date,
        toWalletId: toWalletId,
        walletId: walletId,
      );

  @override
  Future<void> deleteTransaction(String transactionId) async {}

  @override
  Future<void> deleteTransactions(List<String> transactionIds) async {}
}

TransactionModel _t(
        String id, String type, String cat, double amt, DateTime d) =>
    TransactionModel(
        id: id,
        userId: 'u',
        title: id,
        amount: amt,
        type: type,
        category: cat,
        date: d);

/// Straight re-implementation of the old per-call scans.
class _Naive {
  _Naive(this.all, this.sel);
  final List<TransactionModel> all;
  final DateTime sel;

  bool inMonth(TransactionModel t, DateTime m) =>
      t.date.year == m.year && t.date.month == m.month;

  List<TransactionModel> get month =>
      all.where((t) => inMonth(t, sel)).toList();

  double sum(List<TransactionModel> l, String type) =>
      l.where((t) => t.type == type).fold(0.0, (s, t) => s + t.amount);

  List<double> rolling(String type) => [
        for (var i = 5; i >= 0; i--)
          sum(
              all
                  .where((t) => inMonth(t, DateTime(sel.year, sel.month - i)))
                  .toList(),
              type)
      ];

  Map<String, List<double>> trends() {
    // Every category with spending anywhere in the six-month window.
    final first = DateTime(sel.year, sel.month - 5);
    final cats = <String>{
      for (final t in all.where((t) => t.type == 'expense'))
        if (_key(t.date) >= _key(first) && _key(t.date) <= _key(sel)) t.category
    };
    return {
      for (final c in cats)
        c: [
          for (var i = 5; i >= 0; i--)
            all
                .where((t) =>
                    t.type == 'expense' &&
                    t.category == c &&
                    inMonth(t, DateTime(sel.year, sel.month - i)))
                .fold(0.0, (s, t) => s + t.amount)
        ]
    };
  }
}

int _key(DateTime d) => d.year * 12 + d.month;

void _expectSame(TransactionProvider p) {
  final n = _Naive(p.allTransactions, p.selectedMonth);
  expect(p.transactions.map((t) => t.id), n.month.map((t) => t.id));
  expect(p.totalIncome, n.sum(n.month, 'income'));
  expect(p.totalExpenses, n.sum(n.month, 'expense'));
  expect(p.expenses.length, n.month.where((t) => t.type == 'expense').length);
  expect(p.incomeList.length, n.month.where((t) => t.type == 'income').length);
  expect(p.rollingSixMonthExpenseTotals, n.rolling('expense'));
  expect(p.rollingSixMonthIncomeTotals, n.rolling('income'));
  expect(p.categoryTrends, n.trends());
  expect(p.lifetimeBalance,
      p.allTransactions.fold(0.0, (s, t) => s + t.signedAmount));
  for (var i = 0; i < 8; i++) {
    final m = DateTime(p.selectedMonth.year, p.selectedMonth.month - i);
    final rows = p.allTransactions.where((t) => n.inMonth(t, m)).toList();
    expect(p.totalForMonth(m, 'expense'), n.sum(rows, 'expense'));
    expect(p.totalForMonth(m, 'income'), n.sum(rows, 'income'));
    expect(
        p.netCashFlowForMonth(m), rows.fold(0.0, (s, t) => s + t.signedAmount));
  }
  final rec = List.of(n.month)..sort((a, b) => b.date.compareTo(a.date));
  expect(p.recentTransactions.map((t) => t.id).toList(),
      rec.take(5).map((t) => t.id).toList());
}

void main() {
  final now = DateTime.now();
  DateTime ago(int months, [int day = 10]) =>
      DateTime(now.year, now.month - months, day);

  test('cached getters match naive recomputation across mutations', () async {
    final seed = <TransactionModel>[
      for (var i = 0; i < 24; i++)
        _t(
            's$i',
            i % 3 == 0 ? 'income' : 'expense',
            ['Food', 'Rent', 'Fun'][i % 3],
            10.0 + i * 1.5,
            ago(i % 8, 1 + i % 27)),
      _t('tr', 'transfer', 'Transfer', 50, ago(0, 2)),
    ];
    final p = TransactionProvider(service: _Fake(seed));
    await p.fetchTransactions('u');
    _expectSame(p);
    final v0 = p.version;

    // Reads do not bump the version or rebuild the cache.
    p.totalExpenses;
    expect(p.version, v0);
    expect(identical(p.transactions, p.transactions), isTrue);

    await p.addExpense(
        userId: 'u',
        title: 'x',
        amount: 99.5,
        category: 'Food',
        date: ago(0, 3));
    expect(p.version, greaterThan(v0));
    _expectSame(p);

    await p.addExpense(
        userId: 'u', title: 'y', amount: 5, category: 'New', date: ago(2, 3));
    await p.addIncome(
        userId: 'u', title: 'z', amount: 500, category: 'Pay', date: ago(1, 5));
    _expectSame(p);

    await p.deleteTransaction('s1');
    await p.deleteTransactions(['s2', 'n0']);
    _expectSame(p);

    p.setSelectedMonth(ago(1));
    _expectSame(p);
    p.goToPreviousMonth();
    _expectSame(p);
    p.goToNextMonth();
    _expectSame(p);

    p.setCustomDateRange(DateTimeRange(start: ago(2, 1), end: ago(0, 28)));
    final range = p.filteredTransactions;
    expect(
        p.filteredTotalExpenses,
        range
            .where((t) => t.type == 'expense')
            .fold(0.0, (s, t) => s + t.amount));
    expect(
        p.filteredTotalIncome,
        range
            .where((t) => t.type == 'income')
            .fold(0.0, (s, t) => s + t.amount));
    p.clearCustomDateRange();
    expect(p.filteredTransactions.length, p.transactions.length);
    _expectSame(p);

    // Booked rows merge by id: a known id is skipped, a new one lands once.
    p.mergeBooked([
      _t('s5', 'expense', 'Food', 1, ago(0)),
      _t('m1', 'expense', 'Food', 7, ago(0, 4)),
    ]);
    p.mergeBooked([_t('m1', 'expense', 'Food', 7, ago(0, 4))]);
    expect(p.allTransactions.where((t) => t.id == 'm1'), hasLength(1));
    expect(p.allTransactions.where((t) => t.id == 's5'), hasLength(1));
    _expectSame(p);
  });

  test('balanceSeries and change percent keep the old maths', () async {
    final seed = [
      for (var i = 0; i < 20; i++)
        _t('b$i', i.isEven ? 'income' : 'expense', 'C', 20.0 + i,
            now.subtract(Duration(days: i * 9))),
    ];
    final p = TransactionProvider(service: _Fake(seed));
    await p.fetchTransactions('u');
    const window = Duration(days: 90);
    final got = p.balanceSeries(window, openingBalance: 100);
    expect(got, hasLength(24));
    final start = DateTime.now().subtract(window);
    final opening = seed
        .where((t) => t.date.isBefore(start))
        .fold(100.0, (s, t) => s + t.signedAmount);
    final pct = p.balanceChangePercent(window, openingBalance: 100)!;
    expect(
        pct,
        closeTo(
            (p.lifetimeBalance + 100 - opening) / opening.abs() * 100, 1e-9));
    expect(got.last, closeTo(p.lifetimeBalance + 100, 1e-6));
  });
}
