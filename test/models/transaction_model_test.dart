import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel _tx({String? receiptUrl, String? splitId}) => TransactionModel(
      id: 't1',
      userId: 'u',
      title: 'Keells',
      amount: 5000,
      type: 'expense',
      category: 'Food',
      date: DateTime(2026, 9, 20),
      receiptUrl: receiptUrl,
      splitId: splitId,
    );

void main() {
  test('receiptUrl and splitId round-trip through Firestore maps', () {
    final t =
        _tx(receiptUrl: 'https://res.cloudinary.com/x/r.jpg', splitId: 's1');
    final back = TransactionModel.fromMap(t.toMap(), 't1');
    expect(back.receiptUrl, t.receiptUrl);
    expect(back.splitId, 's1');
  });

  test('an older doc without the fields still loads', () {
    final back = TransactionModel.fromMap({
      'userId': 'u',
      'title': 'Old',
      'amount': 10,
      'type': 'expense',
      'category': 'Food',
      'date': Timestamp.fromDate(DateTime(2025, 1, 1)),
    }, 'old');
    expect(back.receiptUrl, isNull);
    expect(back.splitId, isNull);
  });

  test('toMap leaves out unset fields', () {
    final m = _tx().toMap();
    expect(m.containsKey('receiptUrl'), isFalse);
    expect(m.containsKey('splitId'), isFalse);
  });

  test('copyWith keeps the receipt unless told otherwise, and null clears it',
      () {
    final t = _tx(receiptUrl: 'https://r');
    expect(t.copyWith(title: 'x').receiptUrl, 'https://r');
    expect(t.copyWith(receiptUrl: null).receiptUrl, isNull);
    expect(t.copyWith(title: 'x').splitId, t.splitId);
  });

  group('wallets', () {
    TransactionModel row(String type, {String? wallet, String? to}) =>
        TransactionModel(
          id: 't',
          userId: 'u',
          title: 'x',
          amount: 250,
          type: type,
          category: 'Other',
          date: DateTime(2026, 9, 1),
          walletId: wallet,
          toWalletId: to,
        );

    test('walletId and toWalletId round-trip and are omitted when null', () {
      final t = row('transfer', wallet: 'cash', to: 'bank');
      final back = TransactionModel.fromMap(t.toMap(), 't');
      expect(back.walletId, 'cash');
      expect(back.toWalletId, 'bank');
      final m = row('expense').toMap();
      expect(m.containsKey('walletId'), isFalse);
      expect(m.containsKey('toWalletId'), isFalse);
    });

    test('signedAmount: income adds, expense subtracts, transfer is zero', () {
      expect(row('income').signedAmount, 250);
      expect(row('expense').signedAmount, -250);
      expect(row('transfer', wallet: 'a', to: 'b').signedAmount, 0);
      expect(row('transfer', wallet: 'a', to: 'b').isTransfer, isTrue);
      expect(row('expense').isTransfer, isFalse);
    });

    test('copyWith keeps the wallet unless it is changed', () {
      final t = row('expense', wallet: 'cash');
      expect(t.copyWith(title: 'y').walletId, 'cash');
      expect(t.copyWith(walletId: 'bank').walletId, 'bank');
    });
  });
}
