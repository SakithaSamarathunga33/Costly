import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/services/transaction_service.dart';

/// Writes succeed except for titles listed in [failing].
class _FakeService extends TransactionService {
  _FakeService(this.failing);
  final Set<String> failing;
  var _next = 0;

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
  }) async {
    if (failing.contains(title)) throw Exception('offline');
    return TransactionModel(
      id: 'new${_next++}',
      userId: userId,
      title: title,
      amount: amount,
      type: type,
      category: category,
      date: date,
      notes: notes,
      tags: tags,
    );
  }
}

TransactionModel _tx(String title, int day) => TransactionModel(
      id: 'old-$title',
      userId: 'u1',
      title: title,
      amount: 10,
      type: 'expense',
      category: 'Food',
      date: DateTime(2026, 9, day),
    );

void main() {
  test('restores every transaction with a new id', () async {
    final p = TransactionProvider(service: _FakeService({}));
    await p.restoreTransactions([_tx('a', 1), _tx('b', 2)]);
    expect(p.transactions.map((t) => t.title), ['b', 'a']);
    expect(p.transactions.every((t) => t.id.startsWith('new')), isTrue);
  });

  test('keeps what it could restore and throws for the rest', () async {
    final p = TransactionProvider(service: _FakeService({'b'}));
    await expectLater(
      p.restoreTransactions([_tx('a', 1), _tx('b', 2), _tx('c', 3)]),
      throwsA(isA<Exception>().having(
          (e) => e.toString(), 'message', contains('1 of 3'))),
    );
    expect(p.transactions.map((t) => t.title), ['c', 'a']);
    expect(p.error, contains('1 of 3'));
  });
}
