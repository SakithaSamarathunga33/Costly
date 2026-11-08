import 'database_service.dart';
import '../models/savings_goal_model.dart';

class SavingsGoalService {
  final LocalStore _store = localStore('savings_goals');

  Future<List<SavingsGoalModel>> getAll(String userId) async {
    final records =
        await _store.find(await LocalDb.db, finder: forUser(userId));
    final list =
        records.map((r) => SavingsGoalModel.fromMap(r.value, r.key)).toList();
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  Future<SavingsGoalModel> add(SavingsGoalModel goal) async {
    final g = SavingsGoalModel(
      id: newLocalId(),
      userId: goal.userId,
      name: goal.name,
      targetAmount: goal.targetAmount,
      savedAmount: goal.savedAmount,
      icon: goal.icon,
      color: goal.color,
      deadline: goal.deadline,
      createdAt: goal.createdAt,
    );
    await committed((db) => _store.record(g.id).put(db, g.toMap()));
    return g;
  }

  Future<void> update(SavingsGoalModel goal) async {
    await committed((db) => _store.record(goal.id).update(db, {
          'savedAmount': goal.savedAmount,
          'name': goal.name,
          'targetAmount': goal.targetAmount,
          'icon': goal.icon,
          'color': goal.color,
          'deadline': goal.deadline?.toIso8601String(),
        }));
  }

  Future<void> delete(String id) async {
    await committed((db) => _store.record(id).delete(db));
  }
}
