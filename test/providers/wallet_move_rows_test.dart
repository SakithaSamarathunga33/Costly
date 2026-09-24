import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeService extends TransactionService {
  _FakeService(this.rows);
  final List<TransactionModel> rows;
  final updated = <String, Map<String, dynamic>>{};
  final deleted = <String>[];

  @override
  Future<List<TransactionModel>> getTransactions(String userId) async => rows;
  @override
  Future<void> updateMany(Map<String, Map<String, dynamic>> byId) async =>
      updated.addAll(byId);
  @override
  Future<void> deleteTransactions(List<String> ids) async =>
      deleted.addAll(ids);
}

TransactionModel _row(String id, String type,
        {String? wallet, String? to}) =>
    TransactionModel(
      id: id,
      userId: 'u1',
      title: id,
      amount: 10,
      type: type,
      category: type == 'transfer' ? 'Transfer' : 'Food',
      date: DateTime(2026, 9, 1),
      walletId: wallet,
      toWalletId: to,
    );

void main() {
  test('rows move to the target; a transfer folding onto itself is deleted',
      () async {
    final service = _FakeService([
      _row('e1', 'expense', wallet: 'cash'),
      _row('e2', 'expense', wallet: 'main'),
      _row('e3', 'expense'),
      _row('t1', 'transfer', wallet: 'cash', to: 'bank'),
      _row('t2', 'transfer', wallet: 'main', to: 'cash'),
    ]);
    final p = TransactionProvider(service: service);
    await p.fetchTransactions('u1');

    await p.moveWalletRows('cash', 'main');

    expect(service.updated, {
      'e1': {'walletId': 'main'},
      't1': {'walletId': 'main'},
    });
    expect(service.deleted, ['t2']);
    final byId = {for (final t in p.allTransactions) t.id: t};
    expect(byId['e1']!.walletId, 'main');
    expect(byId['e2']!.walletId, 'main');
    expect(byId['e3']!.walletId, isNull);
    expect(byId['t1']!.walletId, 'main');
    expect(byId['t1']!.toWalletId, 'bank');
    expect(byId.containsKey('t2'), isFalse);
  });
}
