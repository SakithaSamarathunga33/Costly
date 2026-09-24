import 'package:expense_tracker/models/budget_model.dart';
import 'package:expense_tracker/models/debt_model.dart';
import 'package:expense_tracker/models/savings_goal_model.dart';
import 'package:flutter_test/flutter_test.dart';

DebtModel _debt(double total, double paid) => DebtModel(
      id: 'd1',
      userId: 'u1',
      name: 'Loan',
      person: 'Sam',
      totalAmount: total,
      paidAmount: paid,
      debtType: 'owed_by_me',
      createdAt: DateTime(2026, 1, 1),
    );

SavingsGoalModel _goal(double target, double saved) => SavingsGoalModel(
      id: 'g1',
      userId: 'u1',
      name: 'Bike',
      targetAmount: target,
      savedAmount: saved,
      createdAt: DateTime(2026, 1, 1),
    );

void main() {
  group('DebtModel', () {
    test('remaining is total minus paid', () {
      expect(_debt(1000, 250).remainingAmount, 750);
    });

    test('overpaying leaves nothing remaining, never a negative', () {
      expect(_debt(1000, 1200).remainingAmount, 0);
    });

    test('progress is a percentage capped at 100', () {
      expect(_debt(1000, 250).progressPercent, 25);
      expect(_debt(1000, 1200).progressPercent, 100);
    });

    test('a zero total has zero progress rather than dividing by zero', () {
      expect(_debt(0, 0).progressPercent, 0);
    });

    test('is settled once paid reaches the total', () {
      expect(_debt(1000, 999.99).isSettled, isFalse);
      expect(_debt(1000, 1000).isSettled, isTrue);
    });
  });

  group('SavingsGoalModel', () {
    test('progress is a percentage capped at 100', () {
      expect(_goal(500, 125).progressPercent, 25);
      expect(_goal(500, 800).progressPercent, 100);
    });

    test('a zero target has zero progress', () {
      expect(_goal(0, 50).progressPercent, 0);
    });

    test('is completed once saved reaches the target', () {
      expect(_goal(500, 499).isCompleted, isFalse);
      expect(_goal(500, 500).isCompleted, isTrue);
    });
  });

  group('BudgetModel', () {
    final budget = BudgetModel(
      id: 'u1_2026_04',
      userId: 'u1',
      year: 2026,
      month: 4,
      overall: 2000,
      categories: {'Food': 400, 'Fun': 0},
    );

    test('overall use is spent over the limit, capped at 100', () {
      expect(budget.overallUsedPercent(500), 25);
      expect(budget.overallUsedPercent(3000), 100);
    });

    test('an unset overall limit reports zero use', () {
      final unset = BudgetModel(id: 'x', userId: 'u1', year: 2026, month: 4);
      expect(unset.overallUsedPercent(500), 0);
    });

    test('category use is spent over that category limit', () {
      expect(budget.categoryUsedPercent('Food', 100), 25);
      expect(budget.categoryUsedPercent('Food', 900), 100);
    });

    test('a zero or missing category limit reports zero use', () {
      expect(budget.categoryUsedPercent('Fun', 50), 0);
      expect(budget.categoryUsedPercent('Travel', 50), 0);
    });

    test('doc id pads the month', () {
      expect(BudgetModel.docId('u1', 2026, 4), 'u1_2026_04');
    });

    test('fromMap reads integer category limits as doubles', () {
      final m = BudgetModel.fromMap({
        'userId': 'u1',
        'year': 2026,
        'month': 4,
        'overall': 2000,
        'categories': {'Food': 400},
      }, 'u1_2026_04');
      expect(m.categories['Food'], 400.0);
      expect(m.overall, 2000.0);
    });
  });
}
