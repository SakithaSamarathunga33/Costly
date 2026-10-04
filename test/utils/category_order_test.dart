import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/utils/category_order.dart';

TransactionModel _t(String cat, int day, {String type = 'expense'}) =>
    TransactionModel(
        id: '$cat$day',
        userId: 'u',
        title: cat,
        amount: 1,
        type: type,
        category: cat,
        date: DateTime(2026, 9, day));

void main() {
  test('most used first, ties by most recent, transfers ignored', () {
    final order = usageOrder([
      _t('Food', 1),
      _t('Food', 2),
      _t('Food', 3),
      _t('Bills', 5),
      _t('Fuel', 9),
      _t('Fuel', 1),
      _t('Transfer', 20, type: 'transfer'),
    ]);
    expect(order, ['Food', 'Fuel', 'Bills']);
  });

  test('used categories lead; the rest keep stored order', () {
    final r = orderByUsage(['A', 'B', 'C', 'D'], (s) => s, ['C', 'Gone', 'A']);
    expect(r, ['C', 'A', 'B', 'D']);
  });

  test('no history leaves the defaults untouched', () {
    final items = ['A', 'B'];
    expect(orderByUsage(items, (s) => s, const []), items);
  });

  test('a known title guesses its latest category, same type only', () {
    TransactionModel t(String title, String cat, int day,
            {String type = 'expense'}) =>
        TransactionModel(
            id: '$title$day',
            userId: 'u',
            title: title,
            amount: 1,
            type: type,
            category: cat,
            date: DateTime(2026, 9, day));
    final txs = [
      t('Uber', 'Transport', 1),
      t('uber ', 'Travel', 5),
      t('Uber', 'Salary', 9, type: 'income'),
    ];
    expect(categoryForTitle(txs, 'expense', ' UBER'), 'Travel');
    expect(categoryForTitle(txs, 'expense', 'Lunch'), isNull);
    expect(categoryForTitle(txs, 'expense', '  '), isNull);
  });
}
