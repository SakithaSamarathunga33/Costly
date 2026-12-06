import 'package:flutter/material.dart';
import '../services/category_service.dart';
import '../utils/constants.dart';
import '../utils/friendly_error.dart';

/// Provider for managing custom user categories.
class CategoryProvider extends ChangeNotifier {
  CategoryProvider({CategoryService? service})
      : _categoryService = service ?? CategoryService();

  final CategoryService _categoryService;

  List<Map<String, dynamic>> _customCategories = [];
  bool _isLoading = false;
  String? _error;

  /// Why the last fetch or write failed; null when it went fine.
  String? get error => _error;

  List<Map<String, dynamic>> get customCategories => _customCategories;
  bool get isLoading => _isLoading;

  /// Get custom expense categories (not restyled built-ins)
  List<Map<String, dynamic>> get customExpenseCategories => _customCategories
      .where((c) => c['type'] == 'expense' && c['builtIn'] != true)
      .toList();

  /// Get custom income categories (not restyled built-ins)
  List<Map<String, dynamic>> get customIncomeCategories => _customCategories
      .where((c) => c['type'] == 'income' && c['builtIn'] != true)
      .toList();

  /// Get all expense categories (built-in, in the user's style, + custom)
  List<Map<String, dynamic>> get allExpenseCategories => [
        ...withOverrides(kExpenseCategories, _customCategories, 'expense'),
        ...customExpenseCategories,
      ];

  /// Get all income categories (built-in, in the user's style, + custom)
  List<Map<String, dynamic>> get allIncomeCategories => [
        ...withOverrides(kIncomeCategories, _customCategories, 'income'),
        ...customIncomeCategories,
      ];

  /// True when [name] (trimmed, any case) is already a category of [type],
  /// built-in or custom. [exceptId] is the custom category being edited, so
  /// keeping or re-casing its own name is fine.
  bool nameTaken(String name, String type, {String? exceptId}) {
    final wanted = name.trim().toLowerCase();
    if (wanted.isEmpty) return false;
    final all = type == 'income' ? allIncomeCategories : allExpenseCategories;
    return all.any((c) =>
        (exceptId == null || c['id'] != exceptId) &&
        (c['name'] as String).trim().toLowerCase() == wanted);
  }

  bool _refuseTaken(String name, String type, {String? exceptId}) {
    if (!nameTaken(name, type, exceptId: exceptId)) return false;
    _error = 'A category called "${name.trim()}" already exists';
    notifyListeners();
    return true;
  }

  /// Fetch custom categories from the device
  Future<void> fetchCustomCategories(String userId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _customCategories = await _categoryService.getCustomCategories(userId);
    } catch (e) {
      debugPrint('Error fetching custom categories: $e');
      _error = friendlyError(e, "Couldn't load your categories");
    }

    _isLoading = false;
    notifyListeners();
  }

  /// Add a new custom category
  Future<bool> addCustomCategory({
    required String userId,
    required String name,
    required String icon,
    required int color,
    required String type,
    bool builtIn = false,
  }) async {
    if (!builtIn && _refuseTaken(name, type)) return false;
    try {
      final category = await _categoryService.addCustomCategory(
        userId: userId,
        name: name,
        icon: icon,
        color: color,
        type: type,
        builtIn: builtIn,
      );
      _customCategories.add(category);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error adding custom category: $e');
      _error = friendlyError(e, "Couldn't save the category");
      notifyListeners();
      return false;
    }
  }

  /// Saves a new colour and icon for a built-in category. Its name is fixed:
  /// transactions store the name, so it stays the key.
  Future<bool> saveBuiltInStyle({
    required String userId,
    required String name,
    required String icon,
    required int color,
    required String type,
  }) async {
    final existing = _customCategories.where(
        (c) => c['builtIn'] == true && c['type'] == type && c['name'] == name);
    if (existing.isNotEmpty) {
      return updateCustomCategory(
          userId: userId,
          categoryId: existing.first['id'] as String,
          name: name,
          icon: icon,
          color: color,
          type: type);
    }
    return addCustomCategory(
        userId: userId,
        name: name,
        icon: icon,
        color: color,
        type: type,
        builtIn: true);
  }

  /// Delete a custom category
  Future<bool> deleteCustomCategory({
    required String userId,
    required String categoryId,
    bool keepRelated = false,
  }) async {
    try {
      await _categoryService.deleteCustomCategory(userId, categoryId,
          keepRelated: keepRelated);
      _customCategories.removeWhere((c) => c['id'] == categoryId);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error deleting custom category: $e');
      _error = friendlyError(e, "Couldn't save the category");
      notifyListeners();
      return false;
    }
  }

  /// Update a custom category
  Future<bool> updateCustomCategory({
    required String userId,
    required String categoryId,
    required String name,
    required String icon,
    required int color,
    required String type,
    bool keepRelated = false,
  }) async {
    final existing = _customCategories.where((c) => c['id'] == categoryId);
    final restyle = existing.isNotEmpty && existing.first['builtIn'] == true;
    if (!restyle && _refuseTaken(name, type, exceptId: categoryId)) {
      return false;
    }
    try {
      await _categoryService.updateCustomCategory(
        userId: userId,
        categoryId: categoryId,
        name: name,
        icon: icon,
        color: color,
        type: type,
        keepRelated: keepRelated,
      );

      final index = _customCategories.indexWhere((c) => c['id'] == categoryId);
      if (index != -1) {
        _customCategories[index] = {
          ..._customCategories[index],
          'name': name,
          'icon': icon,
          'color': color,
          'type': type,
        };
      }

      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Error updating custom category: $e');
      _error = friendlyError(e, "Couldn't save the category");
      notifyListeners();
      return false;
    }
  }

  /// Clear data (on logout)
  void clear() {
    _customCategories = [];
    _error = null;
    notifyListeners();
  }
}
