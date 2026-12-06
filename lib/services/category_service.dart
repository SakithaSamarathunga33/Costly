import 'database_service.dart';

/// Service for managing custom user categories on the device.
class CategoryService {
  final LocalStore _store = localStore('custom_categories');

  /// Fetch all custom categories for a user
  Future<List<Map<String, dynamic>>> getCustomCategories(String userId) async {
    final records =
        await _store.find(await LocalDb.db, finder: forUser(userId));
    return records.map((r) => {...r.value, 'id': r.key}).toList();
  }

  /// Add a new custom category
  Future<Map<String, dynamic>> addCustomCategory({
    required String userId,
    required String name,
    required String icon,
    required int color,
    required String type, // 'expense' or 'income'
    bool builtIn = false, // restyles the built-in category of this name
  }) async {
    final id = newLocalId();
    await committed((db) => _store.record(id).put(db, {
          'userId': userId,
          'name': name,
          'icon': icon,
          'color': color,
          'type': type,
          if (builtIn) 'builtIn': true,
          'createdAt': DateTime.now().toIso8601String(),
        }));

    return {
      'id': id,
      'name': name,
      'icon': icon,
      'color': color,
      'type': type,
      if (builtIn) 'builtIn': true,
    };
  }

  /// Delete a custom category. Budget limits for it go, and recurring
  /// templates and pay-later plans that used it move to the built-in "Other",
  /// all in the same transaction. (A restyled built-in is only a style, so
  /// nothing else moves.)
  /// Delete a custom category. Its budget limit, recurring templates and
  /// pay-later plans move to "Other", unless [keepRelated]: an old duplicate
  /// name, whose rows belong to the other category of that name too.
  Future<void> deleteCustomCategory(String userId, String categoryId,
      {bool keepRelated = false}) async {
    await committed((db) => db.transaction((txn) async {
          final old = await _store.record(categoryId).get(txn);
          await _store.record(categoryId).delete(txn);
          if (old == null || old['builtIn'] == true || keepRelated) return;
          await _moveRelated(
              txn, userId, old['name'] as String, old['type'] as String, null);
        }));
  }

  /// Update a custom category. A new name is carried to budget limits,
  /// recurring templates and pay-later plans in the same transaction.
  Future<void> updateCustomCategory({
    required String userId,
    required String categoryId,
    required String name,
    required String icon,
    required int color,
    required String type,
    bool keepRelated = false,
  }) async {
    await committed((db) => db.transaction((txn) async {
          final old = await _store.record(categoryId).get(txn);
          await _store.record(categoryId).update(txn, {
            'name': name,
            'icon': icon,
            'color': color,
            'type': type,
            'updatedAt': DateTime.now().toIso8601String(),
          });
          if (old == null ||
              old['builtIn'] == true ||
              old['name'] == name ||
              keepRelated) {
            return;
          }
          await _moveRelated(txn, userId, old['name'] as String, type, name);
        }));
  }

  /// Re-keys everything that names [from] (of [type]) to [to], or, when [to]
  /// is null (the category was deleted), drops its budget limits and falls
  /// back to the built-in "Other". Budgets and pay-later plans only exist
  /// for expenses.
  Future<void> _moveRelated(DatabaseClient txn, String userId, String from,
      String type, String? to) async {
    final target = to ?? 'Other';
    final recurring = localStore('recurring_transactions');
    for (final r in await recurring.find(txn,
        finder: Finder(
            filter: Filter.and([
          Filter.equals('userId', userId),
          Filter.equals('type', type),
          Filter.equals('category', from),
        ])))) {
      await recurring.record(r.key).update(txn, {'category': target});
    }
    if (type != 'expense') return;
    final debts = localStore('debts');
    for (final r in await debts.find(txn,
        finder: Finder(
            filter: Filter.and([
          Filter.equals('userId', userId),
          Filter.equals('category', from),
          Filter.greaterThan('installments', 0),
        ])))) {
      await debts.record(r.key).update(txn, {'category': target});
    }
    final budgets = localStore('budgets');
    for (final r in await budgets.find(txn, finder: forUser(userId))) {
      final limits = Map<String, Object?>.from(
          (r.value['categories'] as Map?) ?? const {});
      if (!limits.containsKey(from)) continue;
      final limit = limits.remove(from);
      if (to != null) limits.putIfAbsent(to, () => limit);
      await budgets.record(r.key).update(txn, {'categories': limits});
    }
  }
}
