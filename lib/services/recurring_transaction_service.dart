import 'database_service.dart';
import '../models/recurring_transaction_model.dart';
import '../models/transaction_model.dart';

class RecurringTransactionService {
  final LocalStore _store = localStore('recurring_transactions');
  final LocalStore _transactions = localStore('transactions');

  Future<List<RecurringTransactionModel>> getAll(String userId) async {
    final records =
        await _store.find(await LocalDb.db, finder: forUser(userId));
    return records
        .map((r) => RecurringTransactionModel.fromMap(r.value, r.key))
        .toList();
  }

  Future<RecurringTransactionModel> add(RecurringTransactionModel model) async {
    final withId = RecurringTransactionModel(
      id: newLocalId(),
      userId: model.userId,
      title: model.title,
      amount: model.amount,
      type: model.type,
      category: model.category,
      notes: model.notes,
      frequency: model.frequency,
      nextDueDate: model.nextDueDate,
      isActive: model.isActive,
      endDate: model.endDate,
      anchorDay: model.anchorDay,
      walletId: model.walletId,
    );
    await committed((db) => _store.record(withId.id).put(db, withId.toMap()));
    return withId;
  }

  Future<void> update(RecurringTransactionModel model) async {
    await committed((db) => _store.record(model.id).put(db, model.toMap()));
  }

  /// Saves several templates in one transaction: all of them or none.
  Future<void> updateAll(List<RecurringTransactionModel> models) async {
    await committed((db) => db.transaction((txn) async {
          for (final m in models) {
            await _store.record(m.id).put(txn, m.toMap());
          }
        }));
  }

  /// Books [rows] (ids from [RecurringTransactionModel.rowId]) and saves the
  /// advanced [template] in one transaction, so `nextDueDate` can never move
  /// without its rows.
  Future<void> bookAndAdvance(
      RecurringTransactionModel template, List<TransactionModel> rows) async {
    await committed((db) => db.transaction((txn) async {
          for (final r in rows) {
            await _transactions.record(r.id).put(txn, r.toMap());
          }
          await _store.record(template.id).put(txn, template.toMap());
        }));
  }

  Future<void> delete(String id) async {
    await committed((db) => _store.record(id).delete(db));
  }
}
