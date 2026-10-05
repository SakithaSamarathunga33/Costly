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
}
