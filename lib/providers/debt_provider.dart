import 'package:flutter/material.dart';
import '../models/debt_model.dart';
import '../services/debt_service.dart';
import '../services/notification_service.dart';
import '../utils/friendly_error.dart';
import 'transaction_provider.dart';

class DebtProvider extends ChangeNotifier {
  DebtProvider({DebtService? service}) : _service = service ?? DebtService();

  final DebtService _service;
  List<DebtModel> _debts = [];
  bool _isLoading = false;
  String? _error;
  bool _remindersFailed = false;

  /// Why the last fetch failed; null when it went fine.
  String? get error => _error;

  /// True when the last save worked but its reminders could not be scheduled
  /// ("Saved, reminders not scheduled"). Never fails the save itself.
  bool get remindersFailed => _remindersFailed;

  /// Used in installment reminder text; set by whoever fetches.
  String currencySymbol = '';

  List<DebtModel> get debts => List.unmodifiable(_debts);
  List<DebtModel> get active => _debts.where((d) => !d.isSettled).toList();
  List<DebtModel> get settled => _debts.where((d) => d.isSettled).toList();
  bool get isLoading => _isLoading;

  double get totalOwedByMe => _debts
      .where((d) => d.debtType == 'owed_by_me' && !d.isSettled)
      .fold(0.0, (s, d) => s + d.remainingAmount);

  double get totalOwedToMe => _debts
      .where((d) => d.debtType == 'owed_to_me' && !d.isSettled)
      .fold(0.0, (s, d) => s + d.remainingAmount);

  Future<void> fetchDebts(String userId, {String? currencySymbol}) async {
    if (currencySymbol != null) this.currencySymbol = currencySymbol;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _debts = await _service.getAll(userId);
    } catch (e) {
      _error = friendlyError(e, "Couldn't load debts");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
    await _syncReminders();
  }

  Future<DebtModel> addDebt({
    required String userId,
    required String name,
    required String person,
    required double totalAmount,
    required String debtType,
    DateTime? dueDate,
    String notes = '',
    int installments = 0,
    DateTime? purchaseDate,
    String category = 'Shopping',
  }) async {
    final debt = DebtModel(
      id: '',
      userId: userId,
      name: name,
      person: person,
      totalAmount: _cents(totalAmount),
      debtType: debtType,
      dueDate: dueDate,
      notes: notes,
      createdAt: DateTime.now(),
      installments: installments,
      purchaseDate: purchaseDate,
      category: category,
    );
    final saved = await _service.add(debt);
    _debts.add(saved);
    notifyListeners();
    await _syncReminders();
    return saved;
  }

  static double _cents(double v) => (v * 100).round() / 100;

  /// Adds [amount] (negative takes one back) to what is paid, to the cent.
  /// False, with nothing written, when no debt has [debtId].
  Future<bool> recordPayment(String debtId, double amount) async {
    final idx = _debts.indexWhere((d) => d.id == debtId);
    if (idx == -1) return false;
    final debt = _debts[idx];
    final updated = debt.copyWith(
      paidAmount: _cents(debt.paidAmount + amount)
          .clamp(0, debt.totalAmount)
          .toDouble(),
    );
    await _service.update(updated);
    _debts[idx] = updated;
    notifyListeners();
    await _syncReminders();
    return true;
  }

  /// Records a payment on an ordinary debt and moves the money: an expense
  /// when I owe, income when it is owed to me, in the default wallet (a null
  /// `walletId`). Capped at what remains. False, with nothing recorded, when
  /// the transaction could not be added.
  Future<bool> payDebt(DebtModel debt, double amount, String userId,
      TransactionProvider transactions) async {
    final applied =
        amount < debt.remainingAmount ? amount : debt.remainingAmount;
    if (applied <= 0) return false;
    final iOwe = debt.debtType == 'owed_by_me';
    final title =
        '${iOwe ? 'Paid' : 'Received from'} ${debt.person} · ${debt.name}';
    final add = iOwe ? transactions.addExpense : transactions.addIncome;
    return _bookWithPayment(
      debt,
      applied,
      () => add(
        userId: userId,
        title: title,
        amount: applied,
        category: 'Other',
        date: DateTime.now(),
      ),
    );
  }

  /// Books one installment: an expense in the plan's category dated today,
  /// then the matching payment on the plan. False, with nothing recorded,
  /// when the expense could not be added.
  Future<bool> bookInstallment(
      DebtModel debt, String userId, TransactionProvider transactions) {
    final amount = debt.nextInstallmentAmount;
    final n = debt.paidInstallments + 1;
    return _bookWithPayment(
      debt,
      amount,
      () => transactions.addExpense(
        userId: userId,
        title: '${debt.person} · ${debt.name} ($n/${debt.installments})',
        amount: amount,
        category: debt.category,
        date: DateTime.now(),
      ),
    );
  }

  /// Records the payment before booking the money, so a failed payment (it
  /// throws) leaves nothing booked and a retry cannot book the money twice.
  /// A booking that fails takes the payment back off.
  Future<bool> _bookWithPayment(
      DebtModel debt, double amount, Future<bool> Function() book) async {
    if (!await recordPayment(debt.id, amount)) return false;
    final booked = await book();
    if (!booked) await recordPayment(debt.id, -amount);
    return booked;
  }

  Future<void> deleteDebt(String id) async {
    await _service.delete(id);
    final gone = _debts.where((d) => d.id == id).toList();
    _debts.removeWhere((d) => d.id == id);
    notifyListeners();
    try {
      for (final d in gone) {
        await NotificationService().cancelInstallmentReminders(d);
      }
    } catch (e) {
      debugPrint('Debt reminders: $e');
    }
  }

  /// Reminders are a convenience: a failure here (no permission, plugin
  /// error) is logged and flagged, never thrown into the save that called it.
  Future<void> _syncReminders() async {
    try {
      await NotificationService()
          .syncInstallmentReminders(_debts, currencySymbol: currencySymbol);
      _remindersFailed = false;
    } catch (e) {
      debugPrint('Debt reminders: $e');
      _remindersFailed = true;
    }
  }

  /// Logout: the next account starts from its own fetch.
  void clear() {
    _debts = [];
    _error = null;
    notifyListeners();
  }
}
