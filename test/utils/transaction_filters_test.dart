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
}
