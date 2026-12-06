import 'package:flutter/material.dart';
import '../models/budget_model.dart';
import '../services/budget_service.dart';
import '../utils/friendly_error.dart';

class BudgetProvider extends ChangeNotifier {
  final BudgetService _service = BudgetService();

  BudgetModel? _budget;
  bool _isLoading = false;
  String? _error;

  /// Why the last fetch failed; null when it went fine.
  String? get error => _error;

  BudgetModel? get budget => _budget;
  bool get isLoading => _isLoading;

  bool get hasOverallBudget => (_budget?.overall ?? 0) > 0;

  double overallUsedPercent(double totalExpenses) =>
      _budget?.overallUsedPercent(totalExpenses) ?? 0;

  double categoryUsedPercent(String category, double spent) =>
      _budget?.categoryUsedPercent(category, spent) ?? 0;

  double categoryLimit(String category) => _budget?.categories[category] ?? 0;

  Future<void> fetchBudget(String userId, DateTime month) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _budget = await _service.getBudget(userId, month.year, month.month);
    } catch (e) {
      _error = friendlyError(e, "Couldn't load your budget");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Re-reads the month on screen after a category rename or delete changed
  /// its limits on disk. Nothing to do before the first fetch.
  Future<void> reload(String userId) async {
    final b = _budget;
    if (b == null) return;
    await fetchBudget(userId, DateTime(b.year, b.month));
  }

  Future<void> saveBudget({
    required String userId,
    required DateTime month,
    required double overall,
    required Map<String, double> categories,
  }) async {
    final id = BudgetModel.docId(userId, month.year, month.month);
    final model = BudgetModel(
      id: id,
      userId: userId,
      year: month.year,
      month: month.month,
      overall: overall,
      categories: categories,
    );
    await _service.saveBudget(model);
    _budget = model;
    notifyListeners();
  }

  /// Logout: the next account starts from its own fetch.
  void clear() {
    _budget = null;
    _error = null;
    notifyListeners();
  }
}
