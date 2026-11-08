import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../models/debt_model.dart';
import '../models/recurring_transaction_model.dart';
import '../models/transaction_model.dart';
import '../widgets/money/money_text.dart';

enum InsightKind {
  monthTrend,
  categoryChange,
  savingsPace,
  budgetPace,
  upcoming,
  unusualExpense,
  spendJump,
}

/// Never red: red means a broken budget, and the bell already says that.
enum InsightTone { good, neutral, watch }

/// One thing the user's money means right now, worded for Home's card.
class Insight {
  const Insight({
    required this.kind,
    required this.tone,
    required this.icon,
    required this.title,
    required this.message,
    required this.route,
    required this.score,
    this.category,
  });

  final InsightKind kind;
  final InsightTone tone;
  final IconData icon;
  final String title;
  final String message;

  /// Where tapping the card goes.
  final String route;

  /// Higher first: watch before neutral before good, then by size.
  final double score;

  /// Set when the insight is about one category, so two rules never repeat
  /// the same category.
  final String? category;
}

typedef _Money = String Function(double);

/// What the user's money means, ranked, at most 5. Computed from data the
/// providers already hold and never stored, like `buildAlerts`. Empty when
/// there is too little history; the caller falls back to generic tips.
List<Insight> buildInsights({
  required List<TransactionModel> transactions,
  required List<RecurringTransactionModel> recurring,
  required List<DebtModel> debts,
  required double budgetOverall,
  required String currencySymbol,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  String money(double v) =>
      AppMoneyFormat.currency(currencySymbol, v, decimalDigits: 0);
  final expenses = transactions.where((t) => t.type == 'expense').toList();
  final income = transactions.where((t) => t.type == 'income').toList();

  final rules = <Insight?>[
    _monthTrend(expenses, today, money),
    _categoryChange(expenses, today, money),
    _savingsPace(expenses, income, today, money),
    _budgetPace(expenses, budgetOverall, today, money),
    _upcoming(recurring, debts, today, money),
    _unusualExpense(expenses, today, money),
    _spendJump(expenses, today),
  ];

  final ranked = rules.whereType<Insight>().toList()
    ..sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.kind.index.compareTo(b.kind.index);
    });
  final seen = <String>{};
  final out = <Insight>[];
  for (final i in ranked) {
    if (i.category != null && !seen.add(i.category!.toLowerCase())) continue;
    out.add(i);
    if (out.length == 5) break;
  }
  return out;
}

double _score(InsightTone tone, double magnitude) =>
    const {
          InsightTone.watch: 3,
          InsightTone.neutral: 2,
          InsightTone.good: 1
        }[tone]! *
        10 +
    magnitude.clamp(0, 9);

int _daysIn(DateTime month) => DateTime(month.year, month.month + 1, 0).day;

/// The 1st of the month before [today]'s; `month - 1` wraps January to
/// December of the previous year.
DateTime _lastMonth(DateTime today) => DateTime(today.year, today.month - 1);

/// Day 1 to day [d] of [month]'s month, [d] clamped to that month's length.
bool _inWindow(DateTime date, DateTime month, int d) {
  final start = DateTime(month.year, month.month);
  final end = DateTime(month.year, month.month, min(d, _daysIn(month)) + 1);
  return !date.isBefore(start) && date.isBefore(end);
}

double _sum(Iterable<TransactionModel> rows) =>
    rows.fold(0.0, (s, t) => s + t.amount);

String _monthName(DateTime month) => DateFormat('MMMM').format(month);

Insight? _monthTrend(
    List<TransactionModel> expenses, DateTime today, _Money money) {
  final d = today.day;
  if (d < 3) return null;
  final last = _lastMonth(today);
  final now = _sum(expenses.where((t) => _inWindow(t.date, today, d)));
  final before = _sum(expenses.where((t) => _inWindow(t.date, last, d)));
  if (before <= 0) return null;
  final pct = (now - before) / before * 100;
  if (pct.abs() < 5) return null;
  final down = pct < 0;
  final tone = down
      ? InsightTone.good
      : pct >= 10
          ? InsightTone.watch
          : InsightTone.neutral;
  final p = pct.abs().round();
  return Insight(
    kind: InsightKind.monthTrend,
    tone: tone,
    icon: down ? Symbols.trending_down_rounded : Symbols.trending_up_rounded,
    title: 'Spending is ${down ? 'down' : 'up'} $p%',
    message: "You've spent ${money(now)} so far, $p% "
        "${down ? 'less' : 'more'} than by this day in ${_monthName(last)}.",
    route: '/analytics',
    score: _score(tone, pct.abs() / 10),
  );
}

Insight? _categoryChange(
    List<TransactionModel> expenses, DateTime today, _Money money) {
  final d = today.day;
  if (d < 3) return null;
  final last = _lastMonth(today);
  final now = <String, double>{};
  final before = <String, double>{};
  for (final t in expenses) {
    if (_inWindow(t.date, today, d)) {
      now[t.category] = (now[t.category] ?? 0) + t.amount;
    } else if (_inWindow(t.date, last, d)) {
      before[t.category] = (before[t.category] ?? 0) + t.amount;
    }
  }
  final lastTotal = before.values.fold(0.0, (a, b) => a + b);
  if (lastTotal <= 0) return null;
  (String, double, double)? up;
  (String, double, double)? down;
  for (final cat in before.keys) {
    final n = now[cat] ?? 0;
    final b = before[cat]!;
    if (b <= 0) continue;
    final pct = (n - b) / b * 100;
    if (pct.abs() < 15 || (n - b).abs() < lastTotal * 0.05) continue;
    if (pct > 0 && (up == null || n - b > up.$2 - up.$3)) up = (cat, n, b);
    if (pct < 0 && (down == null || b - n > down.$3 - down.$2)) {
      down = (cat, n, b);
    }
  }
  final pick = up ?? down;
  if (pick == null) return null;
  final (cat, n, b) = pick;
  final pct = (n - b) / b * 100;
  final rising = pct > 0;
  final tone = rising ? InsightTone.watch : InsightTone.good;
  return Insight(
    kind: InsightKind.categoryChange,
    tone: tone,
    icon: rising ? Symbols.north_east_rounded : Symbols.south_east_rounded,
    title: '$cat is ${rising ? 'up' : 'down'} ${pct.abs().round()}%',
    message: '${money(n)} so far vs ${money(b)} by this day in '
        '${_monthName(last)}.',
    route: '/analytics',
    score: _score(tone, pct.abs() / 10),
    category: cat,
  );
}

Insight? _savingsPace(List<TransactionModel> expenses,
    List<TransactionModel> income, DateTime today, _Money money) {
  final d = today.day;
  if (d < 7) return null;
  final days = _daysIn(today);
  final earned = _sum(income.where((t) => _inWindow(t.date, today, days)));
  if (earned <= 0) return null;
  final spent = _sum(expenses.where((t) => _inWindow(t.date, today, d)));
  final left = earned - spent / d * days;
  final good = left > 0;
  final tone = good ? InsightTone.good : InsightTone.watch;
  return Insight(
    kind: InsightKind.savingsPace,
    tone: tone,
    icon: good ? Symbols.savings_rounded : Symbols.warning_rounded,
    title: good ? 'On track to save' : 'Spending is ahead of income',
    message: good
        ? 'On track to save ${money(left)} this month.'
        : "Spending is on pace to pass this month's income by "
            '${money(-left)}.',
    route: '/analytics',
    score: _score(tone, left.abs() / earned * 10),
  );
}

Insight? _budgetPace(List<TransactionModel> expenses, double budget,
    DateTime today, _Money money) {
  final d = today.day;
  if (budget <= 0 || d < 5) return null;
  final spent = _sum(expenses.where((t) => _inWindow(t.date, today, d)));
  // 80% and over is the bell's job.
  if (spent >= budget * 0.8) return null;
  final days = _daysIn(today);
  final rate = spent / d;
  final projected = rate * days;
  if (projected > budget) {
    final day = min(days, (budget / rate).ceil());
    return Insight(
      kind: InsightKind.budgetPace,
      tone: InsightTone.watch,
      icon: Symbols.speed_rounded,
      title: 'Budget pace',
      message: "At this pace you'll pass your budget around the "
          '${_ordinal(day)}.',
      route: '/budget_settings',
      score: _score(InsightTone.watch, (projected - budget) / budget * 10),
    );
  }
  if (projected <= budget * 0.8) {
    return Insight(
      kind: InsightKind.budgetPace,
      tone: InsightTone.good,
      icon: Symbols.verified_rounded,
      title: 'Under budget',
      message: 'On pace to finish ${money(budget - projected)} under budget.',
      route: '/budget_settings',
      score: _score(InsightTone.good, (budget - projected) / budget * 10),
    );
  }
  return null;
}

String _ordinal(int n) {
  if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
  return '$n${const {1: 'st', 2: 'nd', 3: 'rd'}[n % 10] ?? 'th'}';
}

Insight? _upcoming(List<RecurringTransactionModel> recurring,
    List<DebtModel> debts, DateTime today, _Money money) {
  final end = DateTime(today.year, today.month, today.day + 7); // exclusive
  final due = <(String, double)>[];
  for (final r in recurring) {
    if (!r.isActive || r.type != 'expense') continue;
    // A template's nextDueDate moves on once a date is booked, so stepping
    // from it never counts today's booked row again.
    for (var d = r.nextDueDate; d.isBefore(end); d = r.nextAfter(d)) {
      if (r.endDate != null && d.isAfter(r.endDate!)) break;
      if (!d.isBefore(today)) due.add((r.title, r.amount));
    }
  }
  for (final p in debts) {
    if (!p.isPayLater || p.isSettled) continue;
    final next = p.nextDue;
    if (next != null && !next.isBefore(today) && next.isBefore(end)) {
      due.add((p.person, p.nextInstallmentAmount));
    }
  }
  if (due.isEmpty) return null;
  final total = due.fold(0.0, (s, e) => s + e.$2);
  if (total <= 0) return null;
  final names = due.map((e) => e.$1).toSet().toList();
  final who = switch (names.length) {
    1 => names[0],
    2 => '${names[0]} and ${names[1]}',
    _ => '${names[0]}, ${names[1]} and ${names.length - 2} more',
  };
  return Insight(
    kind: InsightKind.upcoming,
    tone: InsightTone.neutral,
    icon: Symbols.event_upcoming_rounded,
    title: 'Coming up',
    message: '${money(total)} due in the next 7 days: $who.',
    route: '/recurring_transactions',
    score: _score(InsightTone.neutral, names.length.toDouble()),
  );
}

Insight? _unusualExpense(
    List<TransactionModel> expenses, DateTime today, _Money money) {
  final from = DateTime(today.year, today.month, today.day - 6);
  (TransactionModel, double)? best;
  for (final t in expenses) {
    final day = DateTime(t.date.year, t.date.month, t.date.day);
    if (day.isBefore(from) || day.isAfter(today)) continue;
    final start = DateTime(day.year, day.month, day.day - 90);
    final prior = [
      for (final o in expenses)
        if (o.category == t.category &&
            o.date.isBefore(day) &&
            !o.date.isBefore(start))
          o.amount
    ]..sort();
    if (prior.length < 5) continue;
    final mid = prior.length ~/ 2;
    final median =
        prior.length.isOdd ? prior[mid] : (prior[mid - 1] + prior[mid]) / 2;
    if (median <= 0) continue;
    final ratio = t.amount / median;
    if (ratio >= 3 && (best == null || ratio > best.$2)) best = (t, ratio);
  }
  if (best == null) return null;
  final (t, ratio) = best;
  final what = t.title.trim().isEmpty ? '' : ' (${t.title.trim()})';
  return Insight(
    kind: InsightKind.unusualExpense,
    tone: InsightTone.watch,
    icon: Symbols.priority_high_rounded,
    title: 'Unusual expense',
    message: '${money(t.amount)} on ${t.category}$what, about '
        '${ratio.round()}× your usual.',
    route: '/transactions_history',
    score: _score(InsightTone.watch, ratio),
    category: t.category,
  );
}

Insight? _spendJump(List<TransactionModel> expenses, DateTime today) {
  final last = _lastMonth(today);
  final now = <String, double>{};
  final before = <String, double>{};
  final label = <String, String>{};
  final category = <String, String>{};
  for (final t in expenses) {
    final key = t.title.trim().toLowerCase();
    if (key.isEmpty) continue;
    if (_inWindow(t.date, today, _daysIn(today))) {
      now[key] = (now[key] ?? 0) + t.amount;
      label[key] ??= t.title.trim();
      category[key] = t.category;
    } else if (_inWindow(t.date, last, _daysIn(last))) {
      before[key] = (before[key] ?? 0) + t.amount;
      label[key] = t.title.trim(); // last month's spelling is the familiar one
    }
  }
  (String, double)? best;
  for (final key in now.keys) {
    final b = before[key];
    if (b == null || b <= 0) continue;
    final pct = (now[key]! - b) / b * 100;
    if (pct >= 20 && (best == null || pct > best.$2)) best = (key, pct);
  }
  if (best == null) return null;
  final (key, pct) = best;
  final p = pct.round();
  return Insight(
    kind: InsightKind.spendJump,
    tone: InsightTone.watch,
    icon: Symbols.trending_up_rounded,
    title: '${label[key]} is up $p%',
    message: '${label[key]} spending is up $p% this month.',
    route: '/transactions_history',
    score: _score(InsightTone.watch, pct / 10),
    category: category[key],
  );
}
