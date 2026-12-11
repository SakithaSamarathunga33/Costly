import 'dart:collection';

import 'package:flutter/material.dart';
import '../models/transaction_model.dart';
import '../utils/friendly_error.dart';
import '../utils/split.dart';
import '../services/transaction_service.dart';

/// TransactionProvider manages all transaction data and calculations
class TransactionProvider extends ChangeNotifier {
  TransactionProvider({TransactionService? service, DateTime Function()? clock})
      : _transactionService = service ?? TransactionService(),
        _clock = clock ?? DateTime.now {
    final n = _clock();
    _selectedMonth = _lastSeenMonth = DateTime(n.year, n.month, 1);
  }

  final TransactionService _transactionService;
  final DateTime Function() _clock;

  List<TransactionModel> _transactions = [];
  bool _isLoading = false;
  String? _error;

  /// First day of the month being viewed (home, history, analytics).
  late DateTime _selectedMonth;

  /// The calendar month the last time anything looked, so a rollover can tell
  /// whether the user was on the then-current month.
  late DateTime _lastSeenMonth;

  DateTime get selectedMonth => _selectedMonth;

  /// True when [selectedMonth] is the actual current calendar month.
  bool get isViewingCurrentMonth {
    final n = _clock();
    return _selectedMonth.year == n.year && _selectedMonth.month == n.month;
  }

  bool get canGoToNextMonth {
    final n = _clock();
    final cur = DateTime(n.year, n.month, 1);
    return _selectedMonth.isBefore(cur);
  }

  void setSelectedMonth(DateTime month) {
    final normalized = DateTime(month.year, month.month, 1);
    final n = _clock();
    final latest = DateTime(n.year, n.month, 1);
    if (normalized.isAfter(latest)) return;
    _selectedMonth = normalized;
    notifyListeners();
  }

  /// Moves the view to the new calendar month when the app has been open past
  /// a rollover and the user was on the month that was current. Someone
  /// browsing an older month stays there. Call on resume and on fetch.
  void syncToCurrentMonth() {
    final n = _clock();
    final now = DateTime(n.year, n.month, 1);
    final wasCurrent = _selectedMonth == _lastSeenMonth;
    final changed = now != _lastSeenMonth;
    _lastSeenMonth = now;
    if (changed && wasCurrent) {
      _selectedMonth = now;
      notifyListeners();
    }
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

  // -- Derived-data cache ---------------------------------------------------
  // Every mutation, month switch, range change and fetch ends in
  // [notifyListeners], which bumps [version] and drops what was derived from the
  // old state. Getters rebuild lazily, once per version.
  int _version = 0;

  /// Bumps on every change a listener is told about; screens memoise on it.
  int get version => _version;

  List<TransactionModel>? _monthList;
  _Stats? _monthStats;
  List<TransactionModel>? _filteredList;
  _Stats? _filteredStats;
  List<TransactionModel>? _recent;
  Map<int, _MonthTotals>? _monthly;
  Map<String, List<double>>? _trends;
  double? _lifetime;
  List<TransactionModel>? _all;
  Map<(int, int, double, int), List<double>>? _series;
  Map<(int, double, int), double?>? _change;

  @override
  void notifyListeners() {
    _version++;
    _monthList = _monthStats = _filteredList = _filteredStats = null;
    _recent = _monthly = _trends = _lifetime = _all = null;
    _series = null;
    _change = null;
    super.notifyListeners();
  }

  static int _monthKey(DateTime d) => d.year * 12 + d.month;

  _Stats get _month => _monthStats ??= _Stats(transactions);

  _Stats get _filtered => _filteredStats ??= _Stats(filteredTransactions);

  /// Income / expense / net per calendar month, built in one pass.
  Map<int, _MonthTotals> get _monthlyTotals {
    final cached = _monthly;
    if (cached != null) return cached;
    final out = <int, _MonthTotals>{};
    for (final t in _transactions) {
      final m = out.putIfAbsent(_monthKey(t.date), _MonthTotals.new);
      if (t.type == 'income') m.income += t.amount;
      if (t.type == 'expense') m.expense += t.amount;
      m.net += t.signedAmount;
    }
    return _monthly = out;
  }

  /// Transactions in the globally selected month (used across dashboard,
  /// history, analytics). Cached and read-only; copy before sorting.
  List<TransactionModel> get transactions =>
      _monthList ??= List.unmodifiable(_transactions.where(_inSelectedMonth));

  /// Every transaction, ignoring the month filter. The balance sparkline walks
  /// these to build a running balance over 1W / 1M / 3M / 1Y.
  List<TransactionModel> get allTransactions =>
      _all ??= UnmodifiableListView(_transactions);

  /// Lifetime income minus expenses — the "total balance" on the hero card.
  /// Callers with wallets add `WalletProvider.totalOpeningBalance`.
  double get lifetimeBalance => _lifetime ??=
      _transactions.fold<double>(0.0, (s, t) => s + t.signedAmount);

  /// Running balance at the end of each of the last [buckets] slices of
  /// [window], oldest first. Lifetime income minus expenses, so the curve shows
  /// the balance itself rather than per-period flow.
  List<double> balanceSeries(Duration window,
          {int buckets = 24, double openingBalance = 0}) =>
      (_series ??= {})[(
        window.inMilliseconds,
        buckets,
        openingBalance,
        _today()
      )] ??= List.unmodifiable(_buildSeries(window, buckets, openingBalance));

  /// Part of the keys of caches that read the clock, so a screen left open
  /// past midnight with no change still moves its window on.
  static int _today() {
    final n = DateTime.now();
    return n.year * 10000 + n.month * 100 + n.day;
  }

  List<double> _buildSeries(
      Duration window, int buckets, double openingBalance) {
    final now = DateTime.now();
    final start = now.subtract(window);
    final step = window.inMilliseconds / buckets;
    // One pass: everything before the window is the opening balance, the rest
    // inside it is walked in date order.
    var running = openingBalance;
    final inWindow = <TransactionModel>[];
    for (final t in _transactions) {
      if (t.date.isBefore(start)) {
        running += t.signedAmount;
      } else if (!t.date.isAfter(now)) {
        inWindow.add(t);
      }
    }
    inWindow.sort((a, b) => a.date.compareTo(b.date));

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
    final cache = _change ??= {};
    final key = (window.inMilliseconds, openingBalance, _today());
    if (cache.containsKey(key)) return cache[key];
    return cache[key] = _buildChange(window, openingBalance);
  }

  double? _buildChange(Duration window, double openingBalance) {
    final start = DateTime.now().subtract(window);
    var opening = openingBalance;
    for (final t in _transactions) {
      if (t.date.isBefore(start)) opening += t.signedAmount;
    }
    if (opening.abs() < 0.01) return null;
    final now = lifetimeBalance + openingBalance;
    return (now - opening) / opening.abs() * 100;
  }

  bool get isLoading => _isLoading;

  /// True once the list reflects the account: after a successful fetch. [clear]
  /// resets it until the refetch lands. The home widget and SMS auto-add wait
  /// for this so a slow or failed fetch never shows "Rs 0".
  bool get hasLoaded => _hasLoaded;
  bool _hasLoaded = false;
  bool _fetchFailed = false;

  /// True when the last fetch threw and nothing was ever loaded (or [clear]
  /// emptied the list first), so the empty list is not the account's truth.
  /// Screens show a Retry state instead of "No transactions yet".
  bool get loadFailed => _fetchFailed && !_hasLoaded;
  String? get error => _error;

  // Calculated values from transactions in [selectedMonth]
  double get totalIncome => _month.income;

  double get totalExpenses => _month.expense;

  /// Get recent transactions (latest 5) within the selected month
  List<TransactionModel> get recentTransactions =>
      _recent ??= List.unmodifiable((List<TransactionModel>.from(transactions)
            ..sort((a, b) => b.date.compareTo(a.date)))
          .take(5));

  /// Get only expenses in selected month
  List<TransactionModel> get expenses => _month.expenseList;

  /// Get only income in selected month
  List<TransactionModel> get incomeList => _month.incomeList;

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
    final moved = <int, TransactionModel>{};
    final gone = <String>[];
    for (var i = 0; i < _transactions.length; i++) {
      final t = _transactions[i];
      if (t.walletId != from && t.toWalletId != from) continue;
      final m = t.copyWith(
        walletId: t.walletId == from ? to : t.walletId,
        toWalletId: t.toWalletId == from ? to : t.toWalletId,
      );
      if (m.isTransfer && m.walletId == m.toWalletId) {
        gone.add(t.id);
      } else {
        updates[t.id] = {
          if (t.walletId == from) 'walletId': to,
          if (t.toWalletId == from) 'toWalletId': to,
        };
        moved[i] = m;
      }
    }
    try {
      if (updates.isNotEmpty) await _transactionService.updateMany(updates);
      if (gone.isNotEmpty) await _transactionService.deleteTransactions(gone);
      // Local state follows the writes, never leads them.
      moved.forEach((i, m) => _transactions[i] = m);
      _transactions.removeWhere((t) => gone.contains(t.id));
    } finally {
      notifyListeners();
    }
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
    List<String> tags = const [],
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
        tags: tags,
        walletId: fromWalletId,
        toWalletId: toWalletId,
      );
      _transactions.insert(0, transaction);
      _transactions.sort((a, b) => b.date.compareTo(a.date));
      notifyListeners();
      return true;
    } catch (e) {
      _error = friendlyError(e);
      notifyListeners();
      return false;
    }
  }

  /// Get expenses grouped by category with totals (selected month)
  Map<String, double> get expensesByCategory => _month.expenseByCategory;

  /// Last 6 months ending at [selectedMonth]: expense totals (oldest -> newest).
  List<double> get rollingSixMonthExpenseTotals => _rollingSix(true);

  List<double> _rollingSix(bool expense) {
    final totals = _monthlyTotals;
    return [
      for (int i = 5; i >= 0; i--)
        switch (totals[_monthKey(
            DateTime(_selectedMonth.year, _selectedMonth.month - i))]) {
          null => 0.0,
          final m => expense ? m.expense : m.income,
        },
    ];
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

  /// Income grouped by category in the selected month.
  Map<String, double> get incomeByCategory => _month.incomeByCategory;

  /// Rolling 6-month INCOME totals (oldest -> newest).
  List<double> get rollingSixMonthIncomeTotals => _rollingSix(false);

  /// Per-category expense totals for each of the last 6 months.
  /// Returns `Map<categoryName, List<double>>` oldest->newest. Read-only.
  Map<String, List<double>> get categoryTrends {
    final cached = _trends;
    if (cached != null) return cached;
    final result = <String, List<double>>{};
    final end = _monthKey(_selectedMonth);
    for (final t in _transactions) {
      if (t.type != 'expense') continue;
      final slot = 5 - (end - _monthKey(t.date));
      if (slot < 0 || slot > 5) continue;
      result.putIfAbsent(t.category, () => List.filled(6, 0.0))[slot] +=
          t.amount;
    }
    return _trends = Map.unmodifiable(result);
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
    final range = _customDateRange;
    if (range == null) return transactions;
    return _filteredList ??= List.unmodifiable(_transactions.where((t) =>
        !t.date.isBefore(range.start) &&
        t.date.isBefore(range.end.add(const Duration(days: 1)))));
  }

  double get filteredTotalExpenses => _filtered.expense;

  double get filteredTotalIncome => _filtered.income;

  Map<String, double> get filteredExpensesByCategory =>
      _filtered.expenseByCategory;

  Map<String, double> get filteredIncomeByCategory =>
      _filtered.incomeByCategory;

  /// Fetch all transactions for the logged-in user
  Future<void> fetchTransactions(String userId) async {
    _isLoading = true;
    _error = null;
    _fetchFailed = false;
    final rolled = _selectedMonth;
    syncToCurrentMonth();
    if (rolled == _selectedMonth) notifyListeners();

    try {
      _transactions = await _transactionService.getTransactions(userId);
      _hasLoaded = true;
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = friendlyError(e, "Couldn't load transactions");
      _fetchFailed = true;
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Adds rows another provider already wrote (recurring bookings) without a
  /// refetch. Ids already present are skipped, so it is safe to call twice or
  /// after a fetch that already saw them.
  void mergeBooked(List<TransactionModel> rows) {
    final have = {for (final t in _transactions) t.id};
    final fresh = rows.where((r) => !have.contains(r.id)).toList();
    if (fresh.isEmpty) return;
    _transactions.addAll(fresh);
    _transactions.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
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
      _error = friendlyError(e);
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
      _error = friendlyError(e);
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
      _error = friendlyError(e);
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
      _error = friendlyError(e);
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
  /// Written in batches; throws if a write failed so the toast can say so
  /// instead of looking like the undo worked.
  Future<void> restoreTransactions(List<TransactionModel> items) async {
    try {
      _transactions.addAll(await _transactionService.restoreMany(items));
      _transactions.sort((a, b) => b.date.compareTo(a.date));
    } catch (e) {
      _error = "Couldn't restore ${items.length} "
          'transaction${items.length == 1 ? '' : 's'}';
      notifyListeners();
      throw Exception(_error);
    }
    notifyListeners();
  }

  /// What the month before [selectedMonth] holds for [type], like for like: when
  /// the current month is on screen only the same days of it count (the 6th
  /// compares with days 1-6 of last month, not with all of it).
  double previousMonthTotal(String type) {
    final prev = DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1);
    if (!isViewingCurrentMonth) return totalForMonth(prev, type);
    final day = _clock().day;
    var sum = 0.0;
    for (final t in _transactions) {
      if (t.type == type &&
          t.date.year == prev.year &&
          t.date.month == prev.month &&
          t.date.day <= day) {
        sum += t.amount;
      }
    }
    return sum;
  }

  /// Total of [type] ('income' | 'expense') in the calendar month containing [month].
  double totalForMonth(DateTime month, String type) {
    final m = _monthlyTotals[_monthKey(month)];
    if (m == null) return 0;
    return type == 'income' ? m.income : (type == 'expense' ? m.expense : 0);
  }

  /// Net cash flow for a calendar month (income adds, expenses subtract).
  double netCashFlowForMonth(DateTime monthStart) =>
      _monthlyTotals[_monthKey(monthStart)]?.net ?? 0;

  /// Clear all data (used on logout)
  void clear() {
    _transactions = [];
    // Not loaded again until a fetch succeeds: a refetch that fails after a
    // restore or erase must not read as "the account is empty".
    _hasLoaded = false;
    _fetchFailed = false;
    _error = null;
    final n = _clock();
    _selectedMonth = _lastSeenMonth = DateTime(n.year, n.month, 1);
    notifyListeners();
  }
}

class _MonthTotals {
  double income = 0;
  double expense = 0;
  double net = 0;
}

/// Totals and category splits of one list, built in a single pass.
class _Stats {
  _Stats(List<TransactionModel> list) {
    for (final t in list) {
      if (t.type == 'income') {
        income += t.amount;
        incomeList.add(t);
        incomeByCategory[t.category] =
            (incomeByCategory[t.category] ?? 0) + t.amount;
      } else if (t.type == 'expense') {
        expense += t.amount;
        expenseList.add(t);
        expenseByCategory[t.category] =
            (expenseByCategory[t.category] ?? 0) + t.amount;
      }
    }
  }

  double income = 0;
  double expense = 0;
  final incomeList = <TransactionModel>[];
  final expenseList = <TransactionModel>[];
  final Map<String, double> incomeByCategory = {};
  final Map<String, double> expenseByCategory = {};
}
