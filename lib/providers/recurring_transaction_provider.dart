import 'package:flutter/material.dart';
import '../models/recurring_transaction_model.dart';
import '../services/recurring_transaction_service.dart';
import '../models/transaction_model.dart';
import '../utils/friendly_error.dart';

class RecurringTransactionProvider extends ChangeNotifier {
  RecurringTransactionProvider({RecurringTransactionService? service})
      : _service = service ?? RecurringTransactionService();

  final RecurringTransactionService _service;

  /// Templates that would book rows into [walletId]; deleting the wallet
  /// is refused while any exist, so no future row is orphaned.
  int templateCountForWallet(String walletId) =>
      _items.where((r) => r.walletId == walletId).length;

  /// Re-points the templates that name [from] at [to] before [from] is deleted.
  /// One batch, so a failure leaves every template where it was.
  Future<void> moveWalletTemplates(String from, String to) async {
    final moved = {
      for (final r in _items)
        if (r.walletId == from) r.id: r.copyWith(walletId: to),
    };
    if (moved.isEmpty) return;
    await _service.updateAll(moved.values.toList());
    // Local state follows the write, never leads it.
    _items = [for (final r in _items) moved[r.id] ?? r];
    notifyListeners();
  }

  /// Re-reads the templates (after a category rename or delete changed them
  /// on disk) without booking anything.
  Future<void> reload(String userId) async {
    try {
      _items = await _service.getAll(userId);
    } catch (e) {
      debugPrint('Recurring: $e');
      _error = friendlyError(e, "Couldn't load recurring transactions");
    }
    notifyListeners();
  }

  List<RecurringTransactionModel> _items = [];
  bool _isLoading = false;
  String? _error;

  /// Why the last fetch or booking run failed; null when it went fine.
  String? get error => _error;

  /// Most rows one template books per run. A template left for years would
  /// otherwise write thousands of rows at once; the rest follow next run.
  static const maxRowsPerRun = 400;

  List<RecurringTransactionModel> get items => List.unmodifiable(_items);
  List<RecurringTransactionModel> get activeItems =>
      _items.where((r) => r.isActive).toList();
  bool get isLoading => _isLoading;

  /// Rows the last [fetchAndProcess] run booked, so the caller can merge them
  /// into its list instead of refetching everything.
  List<TransactionModel> lastBooked = [];

  /// Loads the templates and books everything that has fallen due. Returns how
  /// many transactions were created, so the caller can refresh its list.
  /// Never throws: a failure lands in [error].
  Future<int> fetchAndProcess(String userId) async {
    var created = 0;
    lastBooked = [];
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _items = await _service.getAll(userId);
      created = await _processDue(userId);
    } catch (e) {
      debugPrint('Recurring: $e');
      _error = friendlyError(e, "Couldn't load recurring transactions");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
    return created;
  }

  /// Auto-generate a transaction for every missed due date, not just the
  /// latest: a monthly template left for three months books all three. Each
  /// template's rows and its advanced `nextDueDate` are written in one batch
  /// with fixed row ids, so a re-run cannot double-book.
  Future<int> _processDue(String userId) async {
    final now = DateTime.now();
    var created = 0;
    for (int i = 0; i < _items.length; i++) {
      final item = _items[i];
      if (!item.isActive) continue;

      // One past the cap, so `all.length == due.length` still means "finished".
      final all = item.dueDatesUntil(now, limit: maxRowsPerRun + 1);
      final due = all.take(maxRowsPerRun).toList();
      // A capped template still has rows to book next run: keep it active.
      final ended = all.length == due.length &&
          item.endDate != null &&
          now.isAfter(item.endDate!);
      if (due.isEmpty && !ended) continue;
      final updated = item.copyWith(
        nextDueDate: due.isEmpty ? null : item.nextAfter(due.last),
        isActive: !ended,
      );
      final rows = [
        for (final date in due)
          TransactionModel(
            id: RecurringTransactionModel.rowId(item.id, date),
            userId: userId,
            title: item.title,
            amount: item.amount,
            type: item.type,
            category: item.category,
            date: date,
            notes: item.notes,
            walletId: item.walletId,
          ),
      ];
      try {
        await _service.bookAndAdvance(updated, rows);
      } catch (e) {
        // One bad template must not stop the others.
        debugPrint('Recurring "${item.title}": $e');
        _error = friendlyError(e, "Couldn't book recurring transactions");
        continue;
      }
      created += due.length;
      lastBooked.addAll(rows);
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

  /// Logout: the next account starts from its own fetch.
  void clear() {
    _items = [];
    _error = null;
    notifyListeners();
  }
}
