import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/utils/wallet_balance.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel _tx(String type, double amount,
        {String? wallet, String? to}) =>
    TransactionModel(
      id: '$type$amount$wallet$to',
      userId: 'u',
      title: 'x',
      amount: amount,
      type: type,
      category: type == 'transfer' ? 'Transfer' : 'Other',
      date: DateTime(2026, 9, 1),
      walletId: wallet,
      toWalletId: to,
    );

void main() {
  final txs = [
    _tx('income', 1000, wallet: 'cash'),
    _tx('expense', 300, wallet: 'cash'),
    _tx('income', 5000, wallet: 'bank'),
    _tx('transfer', 200, wallet: 'bank', to: 'cash'),
    _tx('expense', 50), // no wallet: belongs to the default
    _tx('income', 80), // no wallet
  ];

  double bal(String id, {bool isDefault = false, double opening = 0}) =>
      walletBalance(
          walletId: id,
          isDefault: isDefault,
          openingBalance: opening,
          txs: txs);

  test('opening plus income minus expenses, transfers move money across', () {
    expect(bal('cash', opening: 100), 100 + 1000 - 300 + 200);
    expect(bal('bank'), 5000 - 200);
  });

  test('rows with no wallet count for the default wallet only', () {
    expect(bal('cash', isDefault: true, opening: 100),
        100 + 1000 - 300 + 200 - 50 + 80);
    expect(bal('bank', isDefault: false), 5000 - 200);
  });

  test('the wallet balances add up to the app total', () {
    final total =
        bal('cash', isDefault: true, opening: 100) + bal('bank', opening: 10);
    final lifetime = txs.fold(0.0, (s, t) => s + t.signedAmount);
    expect(total, lifetime + 110);
  });

  test('typing what a wallet holds now sets it there, rows untouched', () {
    final cash = WalletModel(
        id: 'cash',
        userId: 'u',
        name: 'Cash',
        isDefault: true,
        createdAt: DateTime(2026));
    // History nets +930 here; the user says it holds 2500.25 today.
    final opening = openingForBalance(2500.25, cash, txs);
    expect(
        bal('cash', isDefault: true, opening: opening), closeTo(2500.25, 1e-9));
    // Starting over at 0 with the same history: the balance is 0, and the
    // app total is just what every wallet holds now.
    final zero = openingForBalance(0, cash, txs);
    expect(bal('cash', isDefault: true, opening: zero), closeTo(0, 1e-9));
  });
}
