import 'package:expense_tracker/models/recurring_transaction_model.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/services/recurring_transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _Fake extends RecurringTransactionService {
  _Fake(this.items, {this.failBatch = false});
  List<RecurringTransactionModel> items;
  final bool failBatch;
  final batches = <List<RecurringTransactionModel>>[];
  var singleUpdates = 0;

  @override
  Future<List<RecurringTransactionModel>> getAll(String userId) async =>
      List.of(items);

  @override
  Future<void> update(RecurringTransactionModel model) async {
    singleUpdates++;
  }

  @override
  Future<void> updateAll(List<RecurringTransactionModel> models) async {
    if (failBatch) throw Exception('disk');
    batches.add(models);
    items = [
      for (final i in items)
        models.firstWhere((m) => m.id == i.id, orElse: () => i),
    ];
  }
}

RecurringTransactionModel _t(String id, String? wallet) =>
    RecurringTransactionModel(
      id: id,
      userId: 'u1',
      title: 'Rent $id',
      amount: 100,
      type: 'expense',
      category: 'Housing',
      frequency: 'monthly',
      nextDueDate: DateTime.now().add(const Duration(days: 30)),
      walletId: wallet,
    );

void main() {
  test('moving a wallet writes every template in one batch', () async {
    final fake = _Fake([_t('a', 'x'), _t('b', 'x'), _t('c', 'y')]);
    final p = RecurringTransactionProvider(service: fake);
    await p.fetchAndProcess('u1');

    await p.moveWalletTemplates('x', 'z');

    expect(fake.batches, hasLength(1));
    expect(fake.batches.single.map((m) => m.id), ['a', 'b']);
    expect(fake.singleUpdates, 0);
    expect(p.items.map((i) => i.walletId), ['z', 'z', 'y']);
  });

  test('a failed batch leaves local state as it was and rethrows', () async {
    final fake = _Fake([_t('a', 'x')], failBatch: true);
    final p = RecurringTransactionProvider(service: fake);
    await p.fetchAndProcess('u1');

    await expectLater(
        p.moveWalletTemplates('x', 'z'), throwsA(isA<Exception>()));

    expect(p.items.single.walletId, 'x');
  });

  test('reload re-reads templates without booking anything', () async {
    final fake = _Fake([_t('a', 'x')]);
    final p = RecurringTransactionProvider(service: fake);
    await p.fetchAndProcess('u1');
    fake.items = [_t('a', 'x').copyWith(category: 'Other')];

    await p.reload('u1');

    expect(p.items.single.category, 'Other');
    expect(p.lastBooked, isEmpty);
  });
}
