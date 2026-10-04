import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel _tx(String? url) => TransactionModel(
    id: 't',
    userId: 'u',
    title: 'x',
    amount: 1,
    type: 'expense',
    category: 'Food',
    date: DateTime(2026, 9, 1),
    receiptUrl: url);

void main() {
  test('an update writes the receipt link when there is one', () {
    expect(TransactionService.updateMap(_tx('https://r'))['receiptUrl'],
        'https://r');
  });

  test('a removed receipt deletes the field instead of leaving the old link',
      () {
    expect(TransactionService.updateMap(_tx(null))['receiptUrl'],
        FieldValue.delete());
  });
}
