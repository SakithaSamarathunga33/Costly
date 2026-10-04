import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/utils/transaction_grouping.dart';

TransactionModel tx(String id, String type, double amount, DateTime date) =>
    TransactionModel(
        id: id,
        userId: 'u',
        title: id,
        amount: amount,
        type: type,
        category: 'Food',
        date: date);

void main() {
  test('groups consecutive same-day transactions and nets income minus expense',
      () {
    final groups = groupByDay([
      tx('a', 'income', 100, DateTime(2026, 3, 14, 18)),
      tx('b', 'expense', 30, DateTime(2026, 3, 14, 9)),
      tx('c', 'expense', 5, DateTime(2026, 3, 13, 12)),
    ]);
    expect(groups.length, 2);
    expect(groups[0].items.length, 2);
    expect(groups[0].net, 70);
    expect(groups[1].net, -5);
    expect(groups[0].day, DateTime(2026, 3, 14));
  });

  test('a transfer does not move the day net', () {
    final groups = groupByDay([
      tx('a', 'income', 100, DateTime(2026, 3, 14, 18)),
      TransactionModel(
          id: 'm',
          userId: 'u',
          title: 'm',
          amount: 999,
          type: 'transfer',
          category: 'Transfer',
          date: DateTime(2026, 3, 14, 12),
          walletId: 'cash',
          toWalletId: 'bank'),
      tx('b', 'expense', 30, DateTime(2026, 3, 14, 9)),
    ]);
    expect(groups.single.net, 70);
  });
}
