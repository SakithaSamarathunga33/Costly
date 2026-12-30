import '../models/transaction_model.dart';

/// This calendar month's money, whatever month Activity is showing.
class MonthMoney {
  const MonthMoney(this.income, this.expenses, this.byCategory);

  final double income;
  final double expenses;

  /// Expenses per category, biggest first.
  final List<(String, double)> byCategory;
}

MonthMoney monthMoney(Iterable<TransactionModel> all, DateTime now) {
  var income = 0.0, expenses = 0.0;
  final by = <String, double>{};
  for (final t in all) {
    if (t.date.year != now.year || t.date.month != now.month) continue;
    if (t.type == 'income') income += t.amount;
    if (t.type == 'expense') {
      expenses += t.amount;
      by[t.category] = (by[t.category] ?? 0) + t.amount;
    }
  }
  final sorted = by.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return MonthMoney(
      income, expenses, [for (final e in sorted) (e.key, e.value)]);
}

/// The three biggest parts, and the rest added up under a null name.
List<(String?, double)> topParts(List<(String, double)> parts) {
  if (parts.length <= 4) return parts;
  return [
    ...parts.take(3),
    (null, parts.skip(3).fold(0.0, (s, p) => s + p.$2)),
  ];
}

/// The month's budget as Home's moon: full when nothing is spent, new when
/// nothing is left.
class MoonBudget {
  MoonBudget({required this.spent, required this.limit, required DateTime now})
      : days = DateTime(now.year, now.month + 1, 0).day - now.day + 1;

  final double spent;
  final double limit;

  /// Days still to pay for, today included.
  final int days;

  String get daysToGo => '$days ${days == 1 ? 'day' : 'days'} to go';

  double get left => limit - spent;

  /// To the cent: spending exactly the limit is not over it.
  bool get over => (left * 100).round() < 0;

  double get lit => limit <= 0 ? 0 : (left / limit).clamp(0.0, 1.0);

  /// "49% left"; never "0% left" while some is, nor "100%" once some is spent.
  String get percentLabel {
    if (over) return 'Over budget';
    if (lit > 0 && lit < 0.01) return 'Under 1% left';
    final pct = (lit * 100).round();
    return '${lit < 1 && pct == 100 ? 99 : pct}% left';
  }

  double get perDay => left <= 0 ? 0 : left / days;
}
