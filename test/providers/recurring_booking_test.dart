import 'package:expense_tracker/models/recurring_transaction_model.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/services/recurring_transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _Fake extends RecurringTransactionService {
  _Fake(this.items, {this.fail = false});
  final List<RecurringTransactionModel> items;
  final bool fail;
  final batches = <(RecurringTransactionModel, List<TransactionModel>)>[];

  @override
  Future<List<RecurringTransactionModel>> getAll(String userId) async => items;

  @override
  Future<void> bookAndAdvance(
      RecurringTransactionModel template, List<TransactionModel> rows) async {
    if (fail) throw Exception('rejected');
    batches.add((template, rows));
  }
}

RecurringTransactionModel _t(String id, String frequency, DateTime start,
        {DateTime? end}) =>
    RecurringTransactionModel(
      id: id,
      userId: 'u1',
      title: 'Rent',
      amount: 100,
      type: 'expense',
      category: 'Housing',
      frequency: frequency,
      nextDueDate: start,
      endDate: end,
    );

void main() {
  test('rowId is the template id plus the zero-padded date', () {
    expect(RecurringTransactionModel.rowId('abc', DateTime(2026, 3, 5)),
        'abc_20260305');
  });

  test('books every missed due date in one batch with deterministic ids',
      () async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month - 2, 1);
    final fake = _Fake([_t('r1', 'monthly', start)]);
    final p = RecurringTransactionProvider(service: fake);

    final created = await p.fetchAndProcess('u1');

    expect(created, 3);
    final (template, rows) = fake.batches.single;
    expect(rows.map((r) => r.id), [
      for (var m = 2; m >= 0; m--)
        RecurringTransactionModel.rowId(
            'r1', DateTime(now.year, now.month - m, 1)),
    ]);
    expect(template.nextDueDate, DateTime(now.year, now.month + 1, 1));
    expect(p.error, isNull);

    // A re-run from the same stored template produces the same ids, so the
    // batch overwrites instead of duplicating.
    final again = _Fake([_t('r1', 'monthly', start)]);
    await RecurringTransactionProvider(service: again).fetchAndProcess('u1');
    expect(again.batches.single.$2.map((r) => r.id), rows.map((r) => r.id));
  });

  test('caps the rows per run and keeps the template active', () async {
    final start = DateTime.now().subtract(const Duration(days: 1000));
    final fake = _Fake([
      _t('r1', 'daily', start,
          end: DateTime.now().subtract(const Duration(days: 1)))
    ]);
    final p = RecurringTransactionProvider(service: fake);

    final created = await p.fetchAndProcess('u1');

    expect(created, RecurringTransactionProvider.maxRowsPerRun);
    expect(fake.batches.single.$1.isActive, isTrue);
  });

  test('a rejected batch is exposed as error, never thrown', () async {
    final start = DateTime.now().subtract(const Duration(days: 3));
    final p = RecurringTransactionProvider(
        service: _Fake([_t('r1', 'daily', start)], fail: true));

    final created = await p.fetchAndProcess('u1');

    expect(created, 0);
    expect(p.error, isNotNull);
    expect(p.isLoading, isFalse);
  });
}
