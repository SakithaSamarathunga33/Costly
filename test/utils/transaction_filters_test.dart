import 'package:flutter/material.dart' show DateTimeRange;
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/utils/transaction_filters.dart';
import 'package:expense_tracker/widgets/transactions/transaction_filter_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel _tx(String id, String type,
        {String? wallet, String? to, String category = 'Food'}) =>
    TransactionModel(
      id: id,
      userId: 'u',
      title: id,
      amount: 100,
      type: type,
      category: type == 'transfer' ? 'Transfer' : category,
      date: DateTime(2026, 9, 10),
      walletId: wallet,
      toWalletId: to,
    );

void main() {
  final rows = [
    _tx('a', 'income', wallet: 'cash'),
    _tx('b', 'expense', wallet: 'cash'),
    _tx('c', 'expense'), // no wallet: the default (main)
    _tx('d', 'transfer', wallet: 'bank', to: 'cash'),
    _tx('e', 'expense', wallet: 'bank', category: 'Bills'),
  ];

  Iterable<String> ids(TransactionFilters f) =>
      applyTransactionFilters(rows, f, defaultWalletId: 'main')
          .map((t) => t.id);

  test('type 3 keeps transfers only; 1 and 2 never include them', () {
    expect(ids(const TransactionFilters(typeIndex: 3)), ['d']);
    expect(ids(const TransactionFilters(typeIndex: 1)), ['a']);
    expect(ids(const TransactionFilters(typeIndex: 2)), ['b', 'c', 'e']);
  });

  test('wallet filter matches rows, unlabelled rows go to the default', () {
    expect(ids(const TransactionFilters(walletIds: {'cash'})), ['a', 'b', 'd']);
    expect(ids(const TransactionFilters(walletIds: {'main'})), ['c']);
    expect(ids(const TransactionFilters(walletIds: {'bank'})), ['d', 'e']);
  });

  test('wallet and category filters combine', () {
    expect(
        ids(const TransactionFilters(
            walletIds: {'bank'}, categories: {'Bills'})),
        ['e']);
  });

  test('a wallet filter counts as active', () {
    const f = TransactionFilters(walletIds: {'cash'});
    expect(f.isActive, isTrue);
    expect(f.activeCount, 1);
    expect(f.copyWith(walletIds: {}).isActive, isFalse);
  });

  group('period', () {
    DateTimeRange r(DateTime a, DateTime b) => DateTimeRange(start: a, end: b);

    test('a whole month goes by its name', () {
      final nov = r(DateTime(2026, 11), DateTime(2026, 11, 30));
      expect(periodLabel(nov), 'November 2026');
      expect(periodPhrase(nov), 'in November 2026');
    });

    test('other ranges give their days, with the year when it changes', () {
      final week = r(DateTime(2026, 12, 7), DateTime(2026, 12, 13));
      expect(periodLabel(week), '7 Dec – 13 Dec 2026');
      expect(periodPhrase(week), 'from 7 Dec to 13 Dec 2026');
      expect(periodLabel(r(DateTime(2026, 12, 28), DateTime(2027, 1, 3))),
          '28 Dec 2026 – 3 Jan 2027');
    });

    test('one day and all time', () {
      final day = r(DateTime(2026, 12, 7), DateTime(2026, 12, 7));
      expect(periodLabel(day), '7 Dec 2026');
      expect(periodPhrase(day), 'on 7 Dec 2026');
      expect(periodLabel(kAllTime), 'All time');
      expect(periodPhrase(kAllTime), 'in any month');
    });
  });

  group('amountSteps', () {
    test('is fine at the low end and coarse at the top', () {
      final steps = amountSteps(95000);
      expect(steps.first, 0);
      expect(steps.last, 95000);
      expect(steps, containsAll([100, 150, 200, 500, 1000, 1500, 50000]));
      expect(steps.where((v) => v > 0 && v <= 2000).length, greaterThan(15));
      expect(
          steps[1] - steps[0], lessThan(steps.last - steps[steps.length - 2]));
    });

    test('always rises, in whole amounts, and stays short enough to step', () {
      for (final top in [1000.0, 5000.0, 10000.0, 95000.0, 2000000.0, 1e12]) {
        final steps = amountSteps(top);
        for (var i = 1; i < steps.length; i++) {
          expect(steps[i], greaterThan(steps[i - 1]), reason: '$top');
          expect(steps[i], steps[i].roundToDouble(), reason: '$top');
        }
        expect(steps.last, top);
        expect(steps.length, lessThan(40), reason: '$top');
      }
    });

    test('one two-million purchase still leaves hundreds to pick', () {
      expect(amountSteps(2000000), containsAll([100, 200, 500, 1000]));
    });
  });
}
