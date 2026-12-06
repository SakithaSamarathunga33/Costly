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
    String? walletId,
    String? toWalletId,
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
      walletId: walletId,
      toWalletId: toWalletId,
    );
  }

  @override
  Future<List<TransactionModel>> restoreMany(
      List<TransactionModel> items) async {
    if (items.any((t) => failing.contains(t.title))) throw Exception('offline');
    return [for (final t in items) t.copyWith(id: 'new${_next++}')];
  }

  @override
  Future<void> deleteTransactions(List<String> transactionIds) async {}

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
    String? walletId,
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
          walletId: walletId,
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
    expect(p.allTransactions.map((t) => t.title), ['b', 'a']);
    expect(p.allTransactions.every((t) => t.id.startsWith('new')), isTrue);
  });

  test('a failed batch restores nothing and throws', () async {
    final p = TransactionProvider(service: _FakeService({'b'}));
    await expectLater(
      p.restoreTransactions([_tx('a', 1), _tx('b', 2), _tx('c', 3)]),
      throwsA(isA<Exception>()
          .having((e) => e.toString(), 'message', contains('3 transactions'))),
    );
    expect(p.allTransactions, isEmpty);
    expect(p.error, contains('3 transactions'));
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
    expect(p.allTransactions.single.splitId, 's1');
    expect(p.allTransactions.single.receiptUrl, 'https://r');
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
    expect(p.splitParts('split1').map((t) => t.amount),
        unorderedEquals([3500, 1500]));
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

    test('clear() waits for the refetch before the empty list is the truth',
        () async {
      final p = TransactionProvider(service: _FakeService({}))..clear();
      expect(p.hasLoaded, isFalse);
      await p.fetchTransactions('u1');
      expect(p.hasLoaded, isTrue);
    });
  });

  group('wallets', () {
    final today = DateTime.now();

    test('a transfer is one row that moves no total', () async {
      final p = TransactionProvider(service: _FakeService({}));
      final ok = await p.addTransfer(
        userId: 'u1',
        fromWalletId: 'cash',
        toWalletId: 'bank',
        amount: 200,
        date: today,
        notes: 'ATM',
      );
      expect(ok, isTrue);
      final row = p.transactions.single;
      expect(row.type, 'transfer');
      expect(row.walletId, 'cash');
      expect(row.toWalletId, 'bank');
      expect(row.category, 'Transfer');
      expect(p.transfers, hasLength(1));
      expect(p.totalIncome, 0);
      expect(p.totalExpenses, 0);
      expect(p.lifetimeBalance, 0);
      expect(p.expenses, isEmpty);
      expect(p.incomeList, isEmpty);
    });

    test('a transfer into the same wallet is refused', () async {
      final p = TransactionProvider(service: _FakeService({}));
      final ok = await p.addTransfer(
          userId: 'u1',
          fromWalletId: 'cash',
          toWalletId: 'cash',
          amount: 200,
          date: today);
      expect(ok, isFalse);
      expect(p.transactions, isEmpty);
      expect(p.error, contains('same wallet'));
    });

    test('expenses carry their wallet and undo keeps it', () async {
      final p = TransactionProvider(service: _FakeService({}));
      await p.addExpense(
          userId: 'u1',
          title: 'Tea',
          amount: 50,
          category: 'Food',
          date: today,
          walletId: 'cash');
      expect(p.transactions.single.walletId, 'cash');
      final row = p.transactions.single;
      await p.deleteTransactions([row.id]);
      await p.restoreTransactions([row]);
      expect(p.transactions.single.walletId, 'cash');
    });

    test('rowCountForWallet counts rows, null rows going to the default',
        () async {
      final p = TransactionProvider(service: _FakeService({}));
      await p.addExpense(
          userId: 'u1',
          title: 'a',
          amount: 1,
          category: 'x',
          date: today,
          walletId: 'cash');
      await p.addExpense(
          userId: 'u1', title: 'b', amount: 1, category: 'x', date: today);
      await p.addTransfer(
          userId: 'u1',
          fromWalletId: 'main',
          toWalletId: 'cash',
          amount: 1,
          date: today);
      expect(p.rowCountForWallet('cash', defaultId: 'main'), 2);
      expect(p.rowCountForWallet('main', defaultId: 'main'), 2);
      expect(p.rowCountForWallet('bank', defaultId: 'main'), 0);
    });

    test('the balance series starts from the opening balances', () async {
      final p = TransactionProvider(service: _FakeService({}));
      await p.addIncome(
          userId: 'u1',
          title: 'Pay',
          amount: 1000,
          category: 'Salary',
          date: today);
      final series =
          p.balanceSeries(const Duration(days: 7), openingBalance: 500);
      expect(series.last, 1500);
      expect(
          p.balanceChangePercent(const Duration(days: 7), openingBalance: 500),
          200);
    });
  });
}
