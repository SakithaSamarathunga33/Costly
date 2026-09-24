import 'package:flutter/material.dart';
import '../models/transaction_model.dart';
import '../utils/split.dart';
import '../services/transaction_service.dart';

/// TransactionProvider manages all transaction data and calculations
class TransactionProvider extends ChangeNotifier {
  TransactionProvider({TransactionService? service})
      : _transactionService = service ?? TransactionService();

  final TransactionService _transactionService;

  List<TransactionModel> _transactions = [];
  bool _isLoading = false;
  String? _error;

  /// First day of the month being viewed (home, history, analytics).
  DateTime _selectedMonth =
      DateTime(DateTime.now().year, DateTime.now().month, 1);

  DateTime get selectedMonth => _selectedMonth;

  /// True when [selectedMonth] is the actual current calendar month.
  bool get isViewingCurrentMonth {
    final n = DateTime.now();
    return _selectedMonth.year == n.year && _selectedMonth.month == n.month;
  }

  bool get canGoToNextMonth {
    final n = DateTime.now();
    final cur = DateTime(n.year, n.month, 1);
    return _selectedMonth.isBefore(cur);
  }

  void setSelectedMonth(DateTime month) {
    final normalized = DateTime(month.year, month.month, 1);
    final n = DateTime.now();
    final latest = DateTime(n.year, n.month, 1);
    if (normalized.isAfter(latest)) return;
    _selectedMonth = normalized;
    notifyListeners();
  }

  void goToPreviousMonth() {
    setSelectedMonth(
        DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1));
  }

  void goToNextMonth() {
    if (!canGoToNextMonth) return;
    setSelectedMonth(
        DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1));
  }

  bool _inSelectedMonth(TransactionModel t) =>
      t.date.year == _selectedMonth.year &&
      t.date.month == _selectedMonth.month;

  /// Transactions in the globally selected month (used across dashboard, history, analytics).
  List<TransactionModel> get transactions =>
      _transactions.where(_inSelectedMonth).toList();

  /// Every transaction, ignoring the month filter. The balance sparkline walks
  /// these to build a running balance over 1W / 1M / 3M / 1Y.
  List<TransactionModel> get allTransactions =>
      List.unmodifiable(_transactions);

  /// Lifetime income minus expenses — the "total balance" on the hero card.
  /// Callers with wallets add `WalletProvider.totalOpeningBalance`.
  double get lifetimeBalance =>
      _transactions.fold(0.0, (s, t) => s + t.signedAmount);

  /// Running balance at the end of each of the last [buckets] slices of
  /// [window], oldest first. Lifetime income minus expenses, so the curve shows
  /// the balance itself rather than per-period flow.
  List<double> balanceSeries(Duration window,
      {int buckets = 24, double openingBalance = 0}) {
    final now = DateTime.now();
    final start = now.subtract(window);
    final step = window.inMilliseconds / buckets;
    // Opening balance: everything that happened before the window.
    var running = _transactions
        .where((t) => t.date.isBefore(start))
        .fold(openingBalance, (s, t) => s + t.signedAmount);
    final inWindow = _transactions
        .where((t) => !t.date.isBefore(start) && !t.date.isAfter(now))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    final series = <double>[];
    var i = 0;
    for (var b = 1; b <= buckets; b++) {
      final edge = start.add(Duration(milliseconds: (step * b).round()));
      while (i < inWindow.length && !inWindow[i].date.isAfter(edge)) {
        running += inWindow[i++].signedAmount;
      }
      series.add(running);
    }
    return series;
  }

  /// Percentage change of the balance across [window] — the balance when the
  /// window opened against the balance now. Null when the opening balance is
  /// zero, since a percentage of nothing says nothing.
  double? balanceChangePercent(Duration window, {double openingBalance = 0}) {
    final start = DateTime.now().subtract(window);
    final opening = _transactions
        .where((t) => t.date.isBefore(start))
        .fold(openingBalance, (s, t) => s + t.signedAmount);
    if (opening.abs() < 0.01) return null;
    final now = lifetimeBalance + openingBalance;
    return (now - opening) / opening.abs() * 100;
  }

  bool get isLoading => _isLoading;

  /// True once the list reflects the account: after a successful fetch, or
  /// after [clear] (erase all empties it for real). The home widget waits for
  /// this so a slow first fetch never shows "Rs 0".
  bool get hasLoaded => _hasLoaded;
  bool _hasLoaded = false;
  String? get error => _error;

  // Calculated values from transactions in [selectedMonth]
  double get totalIncome => transactions
      .where((t) => t.type == 'income')
      .fold(0.0, (sum, t) => sum + t.amount);

  double get totalExpenses => transactions
      .where((t) => t.type == 'expense')
      .fold(0.0, (sum, t) => sum + t.amount);

  /// Income minus expenses for the selected month.
  double get currentBalance => totalIncome - totalExpenses;

  /// Get recent transactions (latest 5) within the selected month
  List<TransactionModel> get recentTransactions {
    final sorted = List<TransactionModel>.from(transactions)
      ..sort((a, b) => b.date.compareTo(a.date));
    return sorted.take(5).toList();
  }

  /// Get only expenses in selected month
  List<TransactionModel> get expenses =>
      transactions.where((t) => t.type == 'expense').toList();

  /// Get only income in selected month
  List<TransactionModel> get incomeList =>
      transactions.where((t) => t.type == 'income').toList();

  List<TransactionModel> get transfers =>
      transactions.where((t) => t.isTransfer).toList();

  /// Rows that name [walletId], plus the unlabelled ones when it is the
  /// default. Transfers count for both wallets they touch.
  int rowCountForWallet(String walletId, {required String defaultId}) {
    bool mine(String? id) =>
        id == walletId || (id == null && walletId == defaultId);
    return _transactions
        .where((t) => mine(t.walletId) || t.toWalletId == walletId)
        .length;
  }

  /// Re-points every row that names [from] at [to], so [from] can be deleted.
  /// A transfer whose two ends land on the same wallet is deleted instead.
  Future<void> moveWalletRows(String from, String to) async {
    final updates = <String, Map<String, dynamic>>{};
    final gone = <String>[];
    for (var i = 0; i < _transactions.length; i++) {
      final t = _transactions[i];
      if (t.walletId != from && t.toWalletId != from) continue;
      final moved = t.copyWith(
        walletId: t.walletId == from ? to : t.walletId,
        toWalletId: t.toWalletId == from ? to : t.toWalletId,
      );
      if (moved.isTransfer && moved.walletId == moved.toWalletId) {
        gone.add(t.id);
      } else {
        updates[t.id] = {
          if (t.walletId == from) 'walletId': to,
          if (t.toWalletId == from) 'toWalletId': to,
        };
        _transactions[i] = moved;
      }
    }
    _transactions.removeWhere((t) => gone.contains(t.id));
    if (updates.isNotEmpty) await _transactionService.updateMany(updates);
    if (gone.isNotEmpty) await _transactionService.deleteTransactions(gone);
    notifyListeners();
  }

  /// Move money between two wallets: one row of type 'transfer' that no
  /// income or expense total ever counts.
  Future<bool> addTransfer({
    required String userId,
    required String fromWalletId,
    required String toWalletId,
    required double amount,
    required DateTime date,
    String notes = '',
  }) async {
    _error = null;
    if (fromWalletId == toWalletId) {
      _error =
          'Pick two different wallets; a transfer into the same wallet does nothing';
      notifyListeners();
      return false;
    }
    try {
      final transaction = await _transactionService.addTransaction(
        userId: userId,
        title: 'Transfer',
        amount: amount,
        type: 'transfer',
        category: 'Transfer',
        date: date,
        notes: notes,
        walletId: fromWalletId,
        toWalletId: toWalletId,
      );
      _transactions.insert(0, transaction);
      _transactions.sort((a, b) => b.date.compareTo(a.date));
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Get expenses grouped by category with totals (selected month)
  Map<String, double> get expensesByCategory {
    final map = <String, double>{};
    for (var t in expenses) {
      map[t.category] = (map[t.category] ?? 0) + t.amount;
    }
    return map;
  }

  /// Monthly expense totals for Jan–Dec of [selectedMonth]'s year (legacy / unused in UI).
  Map<int, double> get monthlyExpenses {
    final y = _selectedMonth.year;
    final map = <int, double>{};
    for (int i = 1; i <= 12; i++) {
      map[i] = 0;
    }
    for (var t in _transactions) {
      if (t.type == 'expense' && t.date.year == y) {
        map[t.date.month] = (map[t.date.month] ?? 0) + t.amount;
      }
    }
    return map;
  }

  /// Last 6 months ending at [selectedMonth]: expense totals (oldest → newest).
  List<double> get rollingSixMonthExpenseTotals {
    final out = <double>[];
    for (int i = 5; i >= 0; i--) {
      final m = DateTime(_selectedMonth.year, _selectedMonth.month - i, 1);
      double sum = 0;
      for (final t in _transactions) {
        if (t.type == 'expense' &&
            t.date.year == m.year &&
            t.date.month == m.month) {
          sum += t.amount;
        }
      }
      out.add(sum);
    }
    return out;
  }

  /// Short labels for [rollingSixMonthExpenseTotals] (same order).
  List<String> get rollingSixMonthLabels {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final out = <String>[];
    for (int i = 5; i >= 0; i--) {
      final m = DateTime(_selectedMonth.year, _selectedMonth.month - i, 1);
      out.add(months[m.month - 1]);
    }
    return out;
  }

  /// Get monthly income totals for the current year
  Map<int, double> get monthlyIncome {
    final now = DateTime.now();
    final map = <int, double>{};
    for (int i = 1; i <= 12; i++) {
      map[i] = 0;
    }
    for (var t in _transactions) {
      if (t.type == 'income' && t.date.year == now.year) {
        map[t.date.month] = (map[t.date.month] ?? 0) + t.amount;
      }
    }
    return map;
  }

  /// Income grouped by category in the selected month.
  Map<String, double> get incomeByCategory {
    final map = <String, double>{};
    for (final t in incomeList) {
      map[t.category] = (map[t.category] ?? 0) + t.amount;
    }
    return map;
  }

  /// Rolling 6-month INCOME totals (oldest → newest).
  List<double> get rollingSixMonthIncomeTotals {
    final out = <double>[];
    for (int i = 5; i >= 0; i--) {
      final m = DateTime(_selectedMonth.year, _selectedMonth.month - i, 1);
      double sum = 0;
      for (final t in _transactions) {
        if (t.type == 'income' &&
            t.date.year == m.year &&
            t.date.month == m.month) {
          sum += t.amount;
        }
      }
      out.add(sum);
    }
    return out;
  }

  /// Per-category expense totals for each of the last 6 months.
  /// Returns `Map<categoryName, List<double>>` oldest→newest.
  Map<String, List<double>> get categoryTrends {
    final categories = expensesByCategory.keys.toList();
    final result = <String, List<double>>{};
    for (final cat in categories) {
      final totals = <double>[];
      for (int i = 5; i >= 0; i--) {
        final m = DateTime(_selectedMonth.year, _selectedMonth.month - i, 1);
        double sum = 0;
        for (final t in _transactions) {
          if (t.type == 'expense' &&
              t.category == cat &&
              t.date.year == m.year &&
              t.date.month == m.month) {
            sum += t.amount;
          }
        }
        totals.add(sum);
      }
      result[cat] = totals;
    }
    return result;
  }

  // ── Date-range filter ──────────────────────────────────────────────────────

  DateTimeRange? _customDateRange;
  DateTimeRange? get customDateRange => _customDateRange;
  bool get hasCustomRange => _customDateRange != null;

  void setCustomDateRange(DateTimeRange? range) {
    _customDateRange = range;
    notifyListeners();
  }

  void clearCustomDateRange() {
    _customDateRange = null;
    notifyListeners();
  }

  /// Transactions filtered by [customDateRange] when set, otherwise [selectedMonth].
  List<TransactionModel> get filteredTransactions {
    if (_customDateRange == null) return transactions;
    return _transactions.where((t) {
      return !t.date.isBefore(_customDateRange!.start) &&
          t.date.isBefore(_customDateRange!.end.add(const Duration(days: 1)));
    }).toList();
  }

  double get filteredTotalExpenses => filteredTransactions
      .where((t) => t.type == 'expense')
      .fold(0.0, (s, t) => s + t.amount);

  double get filteredTotalIncome => filteredTransactions
      .where((t) => t.type == 'income')
      .fold(0.0, (s, t) => s + t.amount);

  Map<String, double> get filteredExpensesByCategory {
    final map = <String, double>{};
    for (final t in filteredTransactions.where((t) => t.type == 'expense')) {
      map[t.category] = (map[t.category] ?? 0) + t.amount;
    }
    return map;
  }

  Map<String, double> get filteredIncomeByCategory {
    final map = <String, double>{};
    for (final t in filteredTransactions.where((t) => t.type == 'income')) {
      map[t.category] = (map[t.category] ?? 0) + t.amount;
    }
    return map;
  }

  /// Fetch all transactions for the logged-in user
  Future<void> fetchTransactions(String userId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _transactions = await _transactionService.getTransactions(userId);
      _hasLoaded = true;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = 'Failed to load transactions: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Add a new expense
  Future<bool> addExpense({
    required String userId,
    required String title,
    required double amount,
    required String category,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
    String? walletId,
  }) async {
    _error = null;
    try {
      final transaction = await _transactionService.addTransaction(
        userId: userId,
        title: title,
        amount: amount,
        type: 'expense',
        category: category,
        date: date,
        notes: notes,
        tags: tags,
        receiptUrl: receiptUrl,
        walletId: walletId,
      );
      _transactions.insert(0, transaction);
      // Re-sort by date
      _transactions.sort((a, b) => b.date.compareTo(a.date));
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Add a new income
  Future<bool> addIncome({
    required String userId,
    required String title,
    required double amount,
    required String category,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
    String? walletId,
  }) async {
    _error = null;
    try {
      final transaction = await _transactionService.addTransaction(
        userId: userId,
        title: title,
        amount: amount,
        type: 'income',
        category: category,
        date: date,
        notes: notes,
        tags: tags,
        receiptUrl: receiptUrl,
        walletId: walletId,
      );
      _transactions.insert(0, transaction);
      _transactions.sort((a, b) => b.date.compareTo(a.date));
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Save one bill split across categories as linked expense rows.
  Future<bool> addSplitExpense({
    required String userId,
    required String title,
    required List<SplitPart> parts,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
    String? walletId,
  }) async {
    _error = null;
    try {
      final total = parts.fold(0.0, (s, p) => s + p.amount);
      if (!splitIsValid(total, parts)) {
        throw Exception('Split parts must add up to the total');
      }
      final rows = await _transactionService.addSplitTransactions(
        userId: userId,
        title: title,
        parts: parts,
        date: date,
        notes: notes,
        tags: tags,
        receiptUrl: receiptUrl,
        walletId: walletId,
      );
      _transactions.addAll(rows);
      _transactions.sort((a, b) => b.date.compareTo(a.date));
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Every loaded row of the split bill [splitId].
  List<TransactionModel> splitParts(String splitId) =>
      _transactions.where((t) => t.splitId == splitId).toList();

  /// Delete all transactions in a category (optionally only of one type)
  Future<bool> deleteTransactionsByCategory(String userId, String category,
      [String? type]) async {
    try {
      await _transactionService.deleteTransactionsByCategory(
          userId, category, type);
      _transactions.removeWhere(
          (t) => t.category == category && (type == null || t.type == type));
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to delete transactions';
      notifyListeners();
      return false;
    }
  }

  /// Delete a transaction
  Future<bool> deleteTransaction(String transactionId) async {
    try {
      await _transactionService.deleteTransaction(transactionId);
      _transactions.removeWhere((t) => t.id == transactionId);
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to delete transaction';
      notifyListeners();
      return false;
    }
  }

  /// Delete several transactions at once (balance totals update via [notifyListeners]).
  Future<bool> deleteTransactions(List<String> transactionIds) async {
    if (transactionIds.isEmpty) return true;
    try {
      await _transactionService.deleteTransactions(transactionIds);
      final idSet = transactionIds.toSet();
      _transactions.removeWhere((t) => idSet.contains(t.id));
      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to delete transactions';
      notifyListeners();
      return false;
    }
  }

  /// Update a transaction
  Future<bool> updateTransaction(TransactionModel transaction) async {
    _error = null;
    try {
      await _transactionService.updateTransaction(transaction);
      final index = _transactions.indexWhere((t) => t.id == transaction.id);
      if (index != -1) {
        _transactions[index] = transaction;
      }
      _transactions.sort((a, b) => b.date.compareTo(a.date));
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Rename a category in all local and remote transactions for a user
  Future<bool> renameCategoryInTransactions({
    required String userId,
    required String oldCategory,
    required String newCategory,
    required String type,
  }) async {
    _error = null;
    try {
      await _transactionService.renameCategoryInTransactions(
        userId: userId,
        oldCategory: oldCategory,
        newCategory: newCategory,
        type: type,
      );

      _transactions = _transactions.map((t) {
        if (t.type == type && t.category == oldCategory) {
          return t.copyWith(category: newCategory);
        }
        return t;
      }).toList();

      notifyListeners();
      return true;
    } catch (e) {
      _error = 'Failed to update category in transactions';
      notifyListeners();
      return false;
    }
  }

  /// Expense totals by category in the calendar month containing [month].
  Map<String, double> expensesByCategoryForMonth(DateTime month) {
    final map = <String, double>{};
    for (final t in _transactions) {
      if (t.type == 'expense' &&
          t.date.year == month.year &&
          t.date.month == month.month) {
        map[t.category] = (map[t.category] ?? 0) + t.amount;
      }
    }
    return map;
  }

  /// Re-create just-deleted transactions (backs the "Undo" toast). New ids are issued.
  ///
  /// Keeps whatever it could restore, then throws if anything failed so the
  /// toast can say so instead of looking like the undo worked.
  Future<void> restoreTransactions(List<TransactionModel> items) async {
    var failed = 0;
    for (final t in items) {
      try {
        _transactions.add(await _transactionService.addTransaction(
          userId: t.userId,
          title: t.title,
          amount: t.amount,
          type: t.type,
          category: t.category,
          date: t.date,
          notes: t.notes,
          tags: t.tags,
          receiptUrl: t.receiptUrl,
          splitId: t.splitId,
          walletId: t.walletId,
          toWalletId: t.toWalletId,
        ));
      } catch (_) {
        failed++;
      }
    }
    _transactions.sort((a, b) => b.date.compareTo(a.date));
    if (failed > 0) {
      _error = "Couldn't restore $failed of ${items.length} "
          'transaction${items.length == 1 ? '' : 's'}';
    }
    notifyListeners();
    if (failed > 0) throw Exception(_error);
  }

  /// Total of [type] ('income' | 'expense') in the calendar month containing [month].
  double totalForMonth(DateTime month, String type) => _transactions
      .where((t) =>
          t.type == type &&
          t.date.year == month.year &&
          t.date.month == month.month)
      .fold<double>(0, (sum, t) => sum + t.amount);

  /// Net cash flow for a calendar month (income adds, expenses subtract).
  double netCashFlowForMonth(DateTime monthStart) {
    final y = monthStart.year;
    final m = monthStart.month;
    return _transactions
        .where((t) => t.date.year == y && t.date.month == m)
        .fold<double>(0, (sum, tx) => sum + tx.signedAmount);
  }

  /// Clear all data (used on logout)
  void clear() {
    _transactions = [];
    _hasLoaded = true;
    _error = null;
    _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
    notifyListeners();
  }
}
