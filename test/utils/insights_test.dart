import 'package:expense_tracker/models/debt_model.dart';
import 'package:expense_tracker/models/recurring_transaction_model.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/utils/insights.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel tx(String category, double amount, DateTime date,
        {String type = 'expense', String? title}) =>
    TransactionModel(
      id: '$category-$amount-$date',
      userId: 'u',
      title: title ?? category,
      amount: amount,
      type: type,
      category: category,
      date: date,
    );

List<Insight> run(List<TransactionModel> txs, DateTime now,
        {double budget = 0}) =>
    buildInsights(
      transactions: txs,
      recurring: const [],
      debts: const [],
      budgetOverall: budget,
      currencySymbol: 'Rs',
      now: now,
    );

Insight? kind(List<Insight> all, InsightKind k) =>
    all.where((i) => i.kind == k).firstOrNull;

void main() {
  final now = DateTime(2026, 10, 10, 15);

  test('no history means no insights', () {
    expect(run(const [], now), isEmpty);
  });

  test('monthTrend compares with the same days of last month', () {
    final all = run([
      tx('Food', 1000, DateTime(2026, 9, 4)),
      tx('Food', 5000, DateTime(2026, 9, 20)), // after day 10: not counted
      tx('Food', 800, DateTime(2026, 10, 3)),
      tx('Move', 5000, DateTime(2026, 10, 4), type: 'transfer'),
    ], now);
    final i = kind(all, InsightKind.monthTrend)!;
    expect(i.tone, InsightTone.good);
    expect(i.title, 'Spending is down 20%');
    expect(i.message,
        "You've spent Rs 800 so far, 20% less than by this day in September.");
    expect(i.route, '/analytics');
  });

  test('monthTrend stays silent under 5% and on day 2', () {
    final small = [
      tx('Food', 1000, DateTime(2026, 9, 2)),
      tx('Food', 970, DateTime(2026, 10, 2)),
    ];
    expect(kind(run(small, now), InsightKind.monthTrend), isNull);
    expect(run(small, DateTime(2026, 10, 2)), isEmpty);
  });

  test('a rise of 10% or more is a watch', () {
    final i = kind(
        run([
          tx('Food', 1000, DateTime(2026, 9, 2)),
          tx('Food', 1200, DateTime(2026, 10, 2)),
        ], now),
        InsightKind.monthTrend)!;
    expect(i.tone, InsightTone.watch);
    expect(i.title, 'Spending is up 20%');
  });

  test('the window clamps to the last day of a shorter month', () {
    final i = kind(
        run([
          tx('Food', 1000, DateTime(2026, 2, 28)),
          tx('Food', 500, DateTime(2026, 3, 31)),
        ], DateTime(2026, 3, 31)),
        InsightKind.monthTrend)!;
    expect(i.title, 'Spending is down 50%');
  });

  test('January compares with December of the previous year', () {
    final i = kind(
        run([
          tx('Food', 1000, DateTime(2026, 12, 5)),
          tx('Food', 1500, DateTime(2027, 1, 5)),
        ], DateTime(2027, 1, 10)),
        InsightKind.monthTrend)!;
    expect(i.message, contains('December'));
  });

  test('categoryChange names the category that rose most', () {
    final i = kind(
        run([
          tx('Food', 1000, DateTime(2026, 9, 2)),
          tx('Transport', 1000, DateTime(2026, 9, 3)),
          tx('Food', 1300, DateTime(2026, 10, 2)),
          tx('Transport', 1000, DateTime(2026, 10, 3)),
        ], now),
        InsightKind.categoryChange)!;
    expect(i.tone, InsightTone.watch);
    expect(i.title, 'Food is up 30%');
    expect(i.message, 'Rs 1,300 so far vs Rs 1,000 by this day in September.');
    expect(i.category, 'Food');
  });

  test('categoryChange ignores small moves and categories with no baseline',
      () {
    final all = run([
      tx('Food', 1000, DateTime(2026, 9, 2)),
      tx('Food', 1100, DateTime(2026, 10, 2)), // +10%: under 15%
      tx('Pets', 400, DateTime(2026, 10, 3)), // nothing last month
    ], now);
    expect(kind(all, InsightKind.categoryChange), isNull);
  });

  test('ranking puts watch before good and keeps one insight per category',
      () {
    final all = run([
      tx('Food', 1000, DateTime(2026, 9, 2)),
      tx('Food', 1300, DateTime(2026, 10, 2)),
    ], now);
    // monthTrend (watch, +30%) and categoryChange (watch, Food) both fire.
    expect(all.map((i) => i.kind),
        [InsightKind.monthTrend, InsightKind.categoryChange]);
    for (var i = 1; i < all.length; i++) {
      expect(all[i - 1].score, greaterThanOrEqualTo(all[i].score));
    }
  });

  test('savingsPace projects this month from the spend so far', () {
    final rows = [
      tx('Salary', 50000, DateTime(2026, 10, 1), type: 'income'),
      tx('Food', 10000, DateTime(2026, 10, 5)),
    ];
    final good = kind(run(rows, now), InsightKind.savingsPace)!;
    // 10,000 over 10 days -> 31,000 projected; 50,000 - 31,000 = 19,000.
    expect(good.tone, InsightTone.good);
    expect(good.message, 'On track to save Rs 19,000 this month.');
    expect(kind(run(rows, DateTime(2026, 10, 6)), InsightKind.savingsPace),
        isNull);
    final over = kind(
        run([
          tx('Salary', 20000, DateTime(2026, 10, 1), type: 'income'),
          tx('Food', 10000, DateTime(2026, 10, 5)),
        ], now),
        InsightKind.savingsPace)!;
    expect(over.tone, InsightTone.watch);
    expect(over.message,
        "Spending is on pace to pass this month's income by Rs 11,000.");
  });

  test('budgetPace warns early and stays silent once the bell takes over',
      () {
    final rows = [tx('Food', 12000, DateTime(2026, 10, 4))];
    final watch = kind(run(rows, now, budget: 30000), InsightKind.budgetPace)!;
    // 1,200 a day reaches 30,000 on day 25.
    expect(watch.tone, InsightTone.watch);
    expect(watch.message,
        "At this pace you'll pass your budget around the 25th.");
    expect(watch.route, '/budget_settings');
    final under = kind(
        run([tx('Food', 10000, DateTime(2026, 10, 4))], now, budget: 40000),
        InsightKind.budgetPace)!;
    expect(under.tone, InsightTone.good);
    expect(under.message, 'On pace to finish Rs 9,000 under budget.');
    expect(
        kind(run([tx('Food', 10000, DateTime(2026, 10, 4))], now,
                budget: 12000),
            InsightKind.budgetPace),
        isNull);
  });

  test('upcoming sums recurring and pay-later due in the next 7 days', () {
    RecurringTransactionModel tpl(String title, double amount, DateTime due,
            {String frequency = 'monthly',
            String type = 'expense',
            bool active = true}) =>
        RecurringTransactionModel(
          id: title,
          userId: 'u',
          title: title,
          amount: amount,
          type: type,
          category: 'Bills',
          frequency: frequency,
          nextDueDate: due,
          isActive: active,
        );
    final all = buildInsights(
      transactions: const [],
      recurring: [
        tpl('Netflix', 1500, DateTime(2026, 10, 12)),
        // Weekly: Oct 11 counts, Oct 18 is past the range.
        tpl('VPS', 1000, DateTime(2026, 10, 11), frequency: 'weekly'),
        // Daily: every day Oct 10..16 counts once each (7 x 10).
        tpl('Coffee', 10, DateTime(2026, 10, 10), frequency: 'daily'),
        tpl('Salary', 90000, DateTime(2026, 10, 11), type: 'income'),
        tpl('Gym', 3000, DateTime(2026, 10, 11), active: false),
        tpl('Rent', 40000, DateTime(2026, 10, 20)),
      ],
      debts: [
        DebtModel(
          id: 'k',
          userId: 'u',
          name: 'Phone',
          person: 'Koko',
          totalAmount: 9000,
          paidAmount: 3000, // 1 of 3 paid -> next is Oct 14, Rs 3,000
          debtType: 'owed_by_me',
          createdAt: DateTime(2026, 9, 14),
          installments: 3,
          purchaseDate: DateTime(2026, 9, 14),
        ),
      ],
      budgetOverall: 0,
      currencySymbol: 'Rs',
      now: now,
    );
    final i = kind(all, InsightKind.upcoming)!;
    expect(i.tone, InsightTone.neutral);
    expect(i.message,
        'Rs 5,570 due in the next 7 days: Netflix, VPS and 2 more.');
    expect(i.route, '/recurring_transactions');
  });

  test('unusualExpense flags a recent expense far above the usual', () {
    final rows = [
      for (var i = 1; i <= 5; i++)
        tx('Shopping', 2000, DateTime(2026, 8, i * 5), title: 'Clothes'),
      tx('Shopping', 6000, DateTime(2026, 10, 8), title: 'Shoes'),
    ];
    final i = kind(run(rows, now), InsightKind.unusualExpense)!;
    expect(i.tone, InsightTone.watch);
    expect(i.message, 'Rs 6,000 on Shopping (Shoes), about 3× your usual.');
    expect(i.category, 'Shopping');
    // Four earlier rows are too few to know what is usual.
    expect(kind(run(rows.sublist(1), now), InsightKind.unusualExpense),
        isNull);
  });

  test('spendJump flags a payment that grew month on month', () {
    final i = kind(
        run([
          tx('Bills', 1000, DateTime(2026, 9, 20), title: 'VPS'),
          tx('Bills', 1240, DateTime(2026, 10, 2), title: ' vps '),
        ], now),
        InsightKind.spendJump)!;
    expect(i.title, 'VPS is up 24%');
    expect(i.message, 'VPS spending is up 24% this month.');
  });

  test('never more than five insights', () {
    final rows = [
      tx('Salary', 20000, DateTime(2026, 10, 1), type: 'income'),
      tx('Food', 1000, DateTime(2026, 9, 2), title: 'VPS'),
      tx('Food', 3000, DateTime(2026, 10, 2), title: 'VPS'),
      for (var i = 1; i <= 5; i++)
        tx('Shopping', 100, DateTime(2026, 8, i * 5)),
      tx('Shopping', 900, DateTime(2026, 10, 9)),
    ];
    final all = buildInsights(
      transactions: rows,
      recurring: [
        RecurringTransactionModel(
          id: 'n',
          userId: 'u',
          title: 'Netflix',
          amount: 1500,
          type: 'expense',
          category: 'Bills',
          frequency: 'monthly',
          nextDueDate: DateTime(2026, 10, 12),
        ),
      ],
      debts: const [],
      budgetOverall: 5000,
      currencySymbol: 'Rs',
      now: now,
    );
    expect(all.length, lessThanOrEqualTo(5));
    expect(all.map((i) => i.category).whereType<String>().toSet().length,
        all.where((i) => i.category != null).length);
  });

  test('a zero baseline category never throws or reports a change', () {
    final all = run([
      tx('Gifts', 0, DateTime(2026, 9, 2)),
      tx('Food', 1000, DateTime(2026, 9, 3)),
      tx('Gifts', 500, DateTime(2026, 10, 2)),
    ], now);
    expect(
        all.where(
            (i) => i.kind == InsightKind.categoryChange && i.category == 'Gifts'),
        isEmpty);
  });

  test('a zero-amount upcoming template does not fire', () {
    final all = buildInsights(
      transactions: const [],
      recurring: [
        RecurringTransactionModel(
          id: 'z',
          userId: 'u',
          title: 'Free',
          amount: 0,
          type: 'expense',
          category: 'Bills',
          frequency: 'monthly',
          nextDueDate: DateTime(2026, 10, 12),
        ),
      ],
      debts: const [],
      budgetOverall: 0,
      currencySymbol: 'Rs',
      now: now,
    );
    expect(kind(all, InsightKind.upcoming), isNull);
  });
}
