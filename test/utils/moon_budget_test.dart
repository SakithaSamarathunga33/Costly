import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/utils/moon_budget.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel _tx(String type, double amount, DateTime date,
        [String category = 'Food']) =>
    TransactionModel(
        id: '$type$amount$date',
        userId: 'u',
        title: 't',
        amount: amount,
        type: type,
        category: category,
        date: date);

void main() {
  final now = DateTime(2026, 12, 27, 9);
  MoonBudget moon(double spent, [double limit = 60000]) =>
      MoonBudget(spent: spent, limit: limit, now: now);

  test('the moon is lit by the share of the budget left', () {
    expect(moon(0).lit, 1);
    expect(moon(30590).lit, closeTo(0.49, 0.001));
    expect(moon(30590).percentLabel, '49% left');
    expect(moon(60000).lit, 0);
    expect(moon(75000).lit, 0);
  });

  test('rounding never claims a full or an empty budget', () {
    expect(moon(1).percentLabel, '99% left');
    expect(moon(59990).percentLabel, 'Under 1% left');
    expect(moon(60000).percentLabel, '0% left');
  });

  test('exactly the limit is not over it, a cent more is', () {
    expect(moon(0.1 + 0.2, 0.3).over, isFalse);
    expect(moon(60000).over, isFalse);
    expect(moon(60000.01).over, isTrue);
    expect(moon(60000.01).percentLabel, 'Over budget');
  });

  test('the daily figure counts today and is never negative', () {
    expect(moon(30590).days, 5);
    expect(moon(30590).perDay, closeTo(5882, 0.01));
    expect(moon(70000).perDay, 0);
    expect(
        MoonBudget(spent: 0, limit: 10, now: DateTime(2026, 12, 31)).days, 1);
  });

  test('one day is singular', () {
    String on(int day) =>
        MoonBudget(spent: 0, limit: 10, now: DateTime(2026, 12, day)).daysToGo;
    expect(on(31), '1 day to go');
    expect(on(30), '2 days to go');
  });

  test('the month skips transfers and other months', () {
    final m = monthMoney([
      _tx('income', 1000, now),
      _tx('expense', 50, now),
      _tx('expense', 80, now, 'Bills'),
      _tx('transfer', 500, now),
      _tx('expense', 999, DateTime(2026, 11, 27)),
      _tx('expense', 999, DateTime(2025, 12, 27)),
    ], now);
    expect((m.income, m.expenses), (1000, 130));
    expect(m.byCategory, [('Bills', 80.0), ('Food', 50.0)]);
  });

  test('past four categories the rest become one part', () {
    final parts = [for (var i = 6; i > 0; i--) ('c$i', i.toDouble())];
    expect(
        topParts(parts), [('c6', 6.0), ('c5', 5.0), ('c4', 4.0), (null, 6.0)]);
    expect(topParts(parts.take(4).toList()), hasLength(4));
  });
}
