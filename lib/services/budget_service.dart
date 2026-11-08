import 'database_service.dart';
import '../models/budget_model.dart';

class BudgetService {
  final LocalStore _store = localStore('budgets');

  Future<BudgetModel?> getBudget(String userId, int year, int month) async {
    final id = BudgetModel.docId(userId, year, month);
    final value = await _store.record(id).get(await LocalDb.db);
    return value == null ? null : BudgetModel.fromMap(value, id);
  }

  Future<void> saveBudget(BudgetModel budget) async {
    await committed((db) => _store.record(budget.id).put(db, budget.toMap()));
  }
}
