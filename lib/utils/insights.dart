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

  final rules = <Insight?>[
    _monthTrend(expenses, today, money),
    _categoryChange(expenses, today, money),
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
    const {InsightTone.watch: 3, InsightTone.neutral: 2, InsightTone.good: 1}[
            tone]! *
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
