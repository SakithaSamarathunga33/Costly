import 'database_service.dart';
import '../models/debt_model.dart';

class DebtService {
  final LocalStore _store = localStore('debts');

  Future<List<DebtModel>> getAll(String userId) async {
    final records =
        await _store.find(await LocalDb.db, finder: forUser(userId));
    final list = records.map((r) => DebtModel.fromMap(r.value, r.key)).toList();
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  Future<DebtModel> add(DebtModel debt) async {
    final d = debt.copyWith(id: newLocalId());
    await committed((db) => _store.record(d.id).put(db, d.toMap()));
    return d;
  }

  Future<void> update(DebtModel debt) async {
    await committed((db) =>
        _store.record(debt.id).update(db, {'paidAmount': debt.paidAmount}));
  }

  Future<void> delete(String id) async {
    await committed((db) => _store.record(id).delete(db));
  }
}
