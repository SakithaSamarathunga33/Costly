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

  /// Delete a custom category
  Future<void> deleteCustomCategory(String userId, String categoryId) async {
    await committed((db) => _store.record(categoryId).delete(db));
  }

  /// Update a custom category
  Future<void> updateCustomCategory({
    required String userId,
    required String categoryId,
    required String name,
    required String icon,
    required int color,
    required String type,
  }) async {
    await committed((db) => _store.record(categoryId).update(db, {
          'name': name,
          'icon': icon,
          'color': color,
          'type': type,
          'updatedAt': DateTime.now().toIso8601String(),
        }));
  }
}
