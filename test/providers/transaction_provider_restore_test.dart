import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/utils/split.dart';

/// Writes succeed except for titles listed in [failing].
class _FakeService extends TransactionService {
  _FakeService(this.failing, {this.failFetch = false});
  final Set<String> failing;
  final bool failFetch;

  @override
  Future<List<TransactionModel>> getTransactions(String userId) async {
    if (failFetch) throw Exception('offline');
    return [];
  }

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
    String? receiptUrl,
    String? splitId,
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
      receiptUrl: receiptUrl,
      splitId: splitId,
    );
  }

  var splitCalls = 0;

  @override
  Future<List<TransactionModel>> addSplitTransactions({
    required String userId,
    required String title,
    required List<SplitPart> parts,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
  }) async {
    splitCalls++;
    return [
      for (final p in parts)
        TransactionModel(
          id: 'new${_next++}',
          userId: userId,
          title: title,
          amount: p.amount,
          type: 'expense',
          category: p.category,
          date: date,
          receiptUrl: receiptUrl,
          splitId: 'split1',
        ),
    ];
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

  test('undo of a split bill keeps its splitId and receipt', () async {
    final p = TransactionProvider(service: _FakeService({}));
    final part = TransactionModel(
      id: 'old',
      userId: 'u1',
      title: 'Keells',
      amount: 3500,
      type: 'expense',
      category: 'Food',
      date: DateTime(2026, 9, 20),
      receiptUrl: 'https://r',
      splitId: 's1',
    );
    await p.restoreTransactions([part]);
    expect(p.transactions.single.splitId, 's1');
    expect(p.transactions.single.receiptUrl, 'https://r');
  });

  test('a split saves every part and splitParts finds them', () async {
    final service = _FakeService({});
    final p = TransactionProvider(service: service);
    final ok = await p.addSplitExpense(
      userId: 'u1',
      title: 'Keells',
      parts: const [SplitPart('Food', 3500), SplitPart('Home', 1500)],
      date: DateTime(2026, 9, 20),
    );
    expect(ok, isTrue);
    expect(p.splitParts('split1').map((t) => t.amount), unorderedEquals([3500, 1500]));
  });

  test('an invalid split is refused before anything is written', () async {
    final service = _FakeService({});
    final p = TransactionProvider(service: service);
    final ok = await p.addSplitExpense(
      userId: 'u1',
      title: 'Keells',
      parts: const [SplitPart('Food', 3500)],
      date: DateTime(2026, 9, 20),
    );
    expect(ok, isFalse);
    expect(service.splitCalls, 0);
    expect(p.error, contains('add up'));
  });

  group('hasLoaded', () {
    test('false until the first fetch succeeds', () async {
      final p = TransactionProvider(service: _FakeService({}));
      expect(p.hasLoaded, isFalse);
      await p.fetchTransactions('u1');
      expect(p.hasLoaded, isTrue);
    });

    test('a failed first fetch leaves it false', () async {
      final p = TransactionProvider(service: _FakeService({}, failFetch: true));
      await p.fetchTransactions('u1');
      expect(p.hasLoaded, isFalse);
    });

    test('clear() means the empty list is the truth (erase all)', () {
      final p = TransactionProvider(service: _FakeService({}))..clear();
      expect(p.hasLoaded, isTrue);
    });
  });
}
