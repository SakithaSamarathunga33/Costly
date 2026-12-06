// Dev-only fakes for tool/preview_main.dart: Firebase-free stand-ins for the
// providers so real screens can be rendered with sample data. Not shipped.
import 'package:flutter/material.dart';
import 'package:expense_tracker/models/budget_model.dart';
import 'package:expense_tracker/models/debt_model.dart';
import 'package:expense_tracker/models/savings_goal_model.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/debt_provider.dart';
import 'package:expense_tracker/providers/savings_goal_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/utils/constants.dart';

class FakeAuth extends ChangeNotifier implements ProfileProvider {
  @override
  bool get isLoading => false;
  @override
  String get userId => 'demo';
  @override
  String get userName => 'Sakitha Samarathunga';
  @override
  @override
  String? get userProfilePicUrl => null;
  @override
  String get userCurrency => 'LKR';
  @override
  String get currencySymbol => 'Rs';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeCategories extends ChangeNotifier implements CategoryProvider {
  @override
  List<Map<String, dynamic>> get customCategories => const [];
  @override
  List<Map<String, dynamic>> get allExpenseCategories => kExpenseCategories;
  @override
  List<Map<String, dynamic>> get allIncomeCategories => kIncomeCategories;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeBudget extends ChangeNotifier implements BudgetProvider {
  final BudgetModel _b = BudgetModel(
    id: 'demo_2026_09',
    userId: 'demo',
    year: 2026,
    month: 9,
    overall: 30000,
    categories: const {
      'Food': 10000,
      'Transport': 8000,
      'Shopping': 10000,
      'Entertainment': 3000
    },
  );
  @override
  BudgetModel? get budget => _b;
  @override
  bool get isLoading => false;
  @override
  bool get hasOverallBudget => true;
  @override
  double categoryLimit(String category) => _b.categories[category] ?? 0;
  @override
  double categoryUsedPercent(String category, double spent) {
    final l = categoryLimit(category);
    return l <= 0 ? 0 : spent / l * 100;
  }

  @override
  double overallUsedPercent(double totalExpenses) =>
      totalExpenses / _b.overall * 100;
  @override
  Future<void> fetchBudget(String userId, DateTime month) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeSavings extends ChangeNotifier implements SavingsGoalProvider {
  final _goals = <SavingsGoalModel>[
    SavingsGoalModel(
        id: '1',
        userId: 'demo',
        name: 'Emergency fund',
        targetAmount: 300000,
        savedAmount: 185000,
        icon: 'savings',
        color: 0xFF14B8A6,
        deadline: DateTime(2027, 3, 1),
        createdAt: DateTime(2026, 1, 1)),
    SavingsGoalModel(
        id: '2',
        userId: 'demo',
        name: 'New laptop',
        targetAmount: 250000,
        savedAmount: 250000,
        icon: 'laptop',
        color: 0xFF3B82F6,
        createdAt: DateTime(2026, 2, 1)),
    SavingsGoalModel(
        id: '3',
        userId: 'demo',
        name: 'Trip to Japan',
        targetAmount: 600000,
        savedAmount: 90000,
        icon: 'flight',
        color: 0xFFF99417,
        deadline: DateTime(2027, 11, 15),
        createdAt: DateTime(2026, 5, 1)),
  ];
  @override
  List<SavingsGoalModel> get goals => _goals;
  @override
  bool get isLoading => false;
  @override
  Future<void> fetchGoals(String userId) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeDebts extends ChangeNotifier implements DebtProvider {
  final _debts = <DebtModel>[
    DebtModel(
        id: '1',
        userId: 'demo',
        name: 'Laptop instalment',
        person: 'Nimal Perera',
        totalAmount: 80000,
        paidAmount: 30000,
        debtType: 'owed_by_me',
        dueDate: DateTime(2026, 10, 5),
        createdAt: DateTime(2026, 6, 1)),
    DebtModel(
        id: '2',
        userId: 'demo',
        name: 'Rent share',
        person: 'Kasun',
        totalAmount: 25000,
        paidAmount: 5000,
        debtType: 'owed_to_me',
        dueDate: DateTime(2026, 9, 25),
        createdAt: DateTime(2026, 8, 1)),
    DebtModel(
        id: '3',
        userId: 'demo',
        name: 'Concert tickets',
        person: 'Amaya',
        totalAmount: 12000,
        paidAmount: 12000,
        debtType: 'owed_to_me',
        createdAt: DateTime(2026, 7, 1)),
  ];
  @override
  List<DebtModel> get debts => _debts;
  @override
  List<DebtModel> get active => _debts.where((d) => !d.isSettled).toList();
  @override
  List<DebtModel> get settled => _debts.where((d) => d.isSettled).toList();
  @override
  bool get isLoading => false;
  @override
  double get totalOwedByMe => _debts
      .where((d) => d.debtType == 'owed_by_me')
      .fold(0.0, (s, d) => s + d.remainingAmount);
  @override
  double get totalOwedToMe => _debts
      .where((d) => d.debtType == 'owed_to_me')
      .fold(0.0, (s, d) => s + d.remainingAmount);
  @override
  Future<void> fetchDebts(String userId, {String? currencySymbol}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Transactions over the last 6 months so Analytics has something to chart.
class FakeTransactions extends ChangeNotifier implements TransactionProvider {
  FakeTransactions() {
    final now = DateTime.now();
    var n = 0;
    void add(String title, String cat, String type, double amt, int monthsBack,
        int day) {
      final d = DateTime(now.year, now.month - monthsBack, day);
      _all.add(TransactionModel(
          id: 'f${n++}',
          userId: 'demo',
          title: title,
          amount: amt,
          type: type,
          category: cat,
          date: d));
    }

    const expenses = <(String, String, double)>[
      ('Groceries', 'Food', 6200),
      ('Dinner out', 'Food', 2400),
      ('Uber rides', 'Transport', 3100),
      ('Fuel', 'Transport', 4200),
      ('Shoes', 'Shopping', 7800),
      ('Netflix', 'Entertainment', 1190),
      ('Electricity', 'Bills', 4300),
      ('Pharmacy', 'Health', 1800),
    ];
    for (var m = 0; m < 6; m++) {
      var i = 0;
      for (final e in expenses) {
        final f = 0.75 + ((m * 7 + i * 3) % 6) * 0.1;
        add(e.$1, e.$2, 'expense', (e.$3 * f).roundToDouble(), m, 2 + i * 3);
        i++;
      }
      add('Salary', 'Salary', 'income', 82000.0 + m * 1500, m, 1);
      if (m.isEven) {
        add('Freelance', 'Freelance', 'income', 14000.0 + m * 900, m, 12);
      }
    }
  }

  final _all = <TransactionModel>[];
  final DateTime _month =
      DateTime(DateTime.now().year, DateTime.now().month, 1);

  bool _sameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;
  List<TransactionModel> _inMonth(DateTime m) =>
      _all.where((t) => _sameMonth(t.date, m)).toList();
  DateTime _back(int i) => DateTime(_month.year, _month.month - i, 1);

  @override
  DateTime get selectedMonth => _month;
  @override
  bool get isViewingCurrentMonth => true;
  @override
  bool get hasCustomRange => false;
  @override
  DateTimeRange? get customDateRange => null;
  @override
  void clearCustomDateRange() {}
  @override
  List<TransactionModel> get transactions => _inMonth(_month);
  @override
  List<TransactionModel> get filteredTransactions => transactions;
  @override
  double totalForMonth(DateTime month, String type) => _inMonth(month)
      .where((t) => t.type == type)
      .fold(0.0, (s, t) => s + t.amount);
  @override
  double get filteredTotalExpenses => totalForMonth(_month, 'expense');
  @override
  double get filteredTotalIncome => totalForMonth(_month, 'income');
  @override
  Map<String, double> expensesByCategoryForMonth(DateTime month) {
    final out = <String, double>{};
    for (final t in _inMonth(month).where((t) => t.type == 'expense')) {
      out[t.category] = (out[t.category] ?? 0) + t.amount;
    }
    return out;
  }

  @override
  Map<String, double> get filteredExpensesByCategory =>
      expensesByCategoryForMonth(_month);
  @override
  Map<String, double> get filteredIncomeByCategory {
    final out = <String, double>{};
    for (final t in transactions.where((t) => t.type == 'income')) {
      out[t.category] = (out[t.category] ?? 0) + t.amount;
    }
    return out;
  }

  @override
  List<double> get rollingSixMonthExpenseTotals =>
      [for (var i = 5; i >= 0; i--) totalForMonth(_back(i), 'expense')];
  @override
  List<double> get rollingSixMonthIncomeTotals =>
      [for (var i = 5; i >= 0; i--) totalForMonth(_back(i), 'income')];
  @override
  List<String> get rollingSixMonthLabels {
    const m = [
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
      'Dec'
    ];
    return [for (var i = 5; i >= 0; i--) m[_back(i).month - 1]];
  }

  @override
  Map<String, List<double>> get categoryTrends {
    final cats = <String>{
      for (final t in _all.where((t) => t.type == 'expense')) t.category
    };
    return {
      for (final c in cats)
        c: [
          for (var i = 5; i >= 0; i--)
            expensesByCategoryForMonth(_back(i))[c] ?? 0
        ],
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
