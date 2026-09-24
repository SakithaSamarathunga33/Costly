import 'package:flutter/material.dart';
import '../models/recurring_transaction_model.dart';
import '../services/recurring_transaction_service.dart';
import '../services/transaction_service.dart';

class RecurringTransactionProvider extends ChangeNotifier {
  RecurringTransactionProvider({
    RecurringTransactionService? service,
    TransactionService? txService,
  })  : _service = service ?? RecurringTransactionService(),
        _txService = txService ?? TransactionService();

  final RecurringTransactionService _service;
  final TransactionService _txService;

  /// Templates that would book rows into [walletId]; deleting the wallet
  /// is refused while any exist, so no future row is orphaned.
  int templateCountForWallet(String walletId) =>
      _items.where((r) => r.walletId == walletId).length;

  /// Re-points the templates that name [from] at [to] before [from] is deleted.
  Future<void> moveWalletTemplates(String from, String to) async {
    for (var i = 0; i < _items.length; i++) {
      if (_items[i].walletId != from) continue;
      _items[i] = _items[i].copyWith(walletId: to);
      await _service.update(_items[i]);
    }
    notifyListeners();
  }

  List<RecurringTransactionModel> _items = [];
  bool _isLoading = false;

  List<RecurringTransactionModel> get items => List.unmodifiable(_items);
  List<RecurringTransactionModel> get activeItems =>
      _items.where((r) => r.isActive).toList();
  bool get isLoading => _isLoading;

  /// Loads the templates and books everything that has fallen due. Returns how
  /// many transactions were created, so the caller can refresh its list.
  Future<int> fetchAndProcess(String userId) async {
    var created = 0;
    _isLoading = true;
    notifyListeners();
    try {
      _items = await _service.getAll(userId);
      created = await _processDue(userId);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
    return created;
  }

  /// Auto-generate a transaction for every missed due date, not just the
  /// latest: a monthly template left for three months books all three.
  Future<int> _processDue(String userId) async {
    final now = DateTime.now();
    var created = 0;
    for (int i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (!item.isActive) continue;

      final due = item.dueDatesUntil(now);
      for (final date in due) {
        await _txService.addTransaction(
          userId: userId,
          title: item.title,
          amount: item.amount,
          type: item.type,
          category: item.category,
          date: date,
          notes: item.notes,
          walletId: item.walletId,
        );
        created++;
      }

      final ended = item.endDate != null && now.isAfter(item.endDate!);
      if (due.isEmpty && !ended) continue;
      final updated = item.copyWith(
        nextDueDate: due.isEmpty ? null : item.nextAfter(due.last),
        isActive: !ended,
      );
      await _service.update(updated);
      _items[i] = updated;
    }
    return created;
  }

  Future<void> add({
    required String userId,
    required String title,
    required double amount,
    required String type,
    required String category,
    required String frequency,
    required DateTime startDate,
    String notes = '',
    DateTime? endDate,
    String? walletId,
  }) async {
    final model = RecurringTransactionModel(
      id: '',
      userId: userId,
      title: title,
      amount: amount,
      type: type,
      category: category,
      notes: notes,
      frequency: frequency,
      nextDueDate: startDate,
      endDate: endDate,
      walletId: walletId,
    );
    final saved = await _service.add(model);
    _items.add(saved);
    notifyListeners();
  }

  Future<void> toggleActive(RecurringTransactionModel item) async {
    final updated = item.copyWith(isActive: !item.isActive);
    await _service.update(updated);
    final idx = _items.indexWhere((r) => r.id == item.id);
    if (idx != -1) _items[idx] = updated;
    notifyListeners();
  }

  Future<void> updateItem(RecurringTransactionModel updated) async {
    await _service.update(updated);
    final idx = _items.indexWhere((r) => r.id == updated.id);
    if (idx != -1) _items[idx] = updated;
    notifyListeners();
  }

  Future<void> delete(String id) async {
    await _service.delete(id);
    _items.removeWhere((r) => r.id == id);
    notifyListeners();
  }
}
