# Insight Engine Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Compute ranked, data-driven insights ("Food is up 18%", "On track to save Rs 18,200") from data the providers already hold, and show them in Home's rotating card instead of generic tips.

**Architecture:** A pure function `buildInsights(...)` in `lib/utils/insights.dart` built from seven small rule functions. Each returns one `Insight?`; the function ranks them, drops duplicate categories, and caps the list at 5. This mirrors `buildAlerts` in `lib/utils/alerts.dart`. `RotatingTip` accepts the list and falls back to `kTips` when it is empty. Home computes the list in `build`.

**Tech Stack:** Flutter 3.47, Dart 3, `intl` (month names), `material_symbols_icons`, `flutter_test`. No new dependencies.

**Spec:** `docs/superpowers/specs/2026-10-05-insight-engine-design.md`

## Global Constraints

- Window = day 1 to day *d* of a month, where *d* is today's day of month. Last month's window ends at `min(d, days in last month)`.
- Transfers (`type == 'transfer'`) never count. Expenses are `type == 'expense'`, income is `type == 'income'`.
- Money is formatted with `AppMoneyFormat.currency(currencySymbol, value, decimalDigits: 0)`, e.g. `Rs 46,300`.
- Thresholds, verbatim: monthTrend `d ≥ 3`, |change| ≥ 5%, up ≥ 10% → watch; categoryChange `d ≥ 3`, change ≥ 15% **and** |difference| ≥ 5% of last month's window total; savingsPace `d ≥ 7`, income > 0; budgetPace budget > 0, spent < 80% of budget, `d ≥ 5`, good when projected ≤ 80% of budget; upcoming = today through today + 6; unusualExpense = last 7 days, ≥ 3× the median of the prior 90 days in the same category, ≥ 5 samples; spendJump = title (trimmed, case-insensitive) paid in both months, this month ≥ 20% above last month.
- `score = toneWeight × 10 + min(magnitude, 9)` with watch 3, neutral 2, good 1. Sort by score (highest first, ties by `InsightKind` index), keep the higher score per category, at most 5.
- Pay-later plans use `nextDue` / `nextInstallmentAmount`, never `dueDate`. Tones are never red: good → `income`, watch → `gold`, neutral → `lavender`.
- Work and commit on `main` (the user's standing instruction this session). End every commit message with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. The first two days of a month: month rules stay silent and nothing divides by zero. Test in Task 1 ("silent on day 2").
2. January compares with December of the previous year. `DateTime(y, m - 1, 1)` must wrap. Test in Task 1.
3. A daily recurring template must not loop past the 7-day range or count a date twice. Test in Task 3.
4. A category with no spend last month but spend this month has no baseline. It must be skipped, not produce `Infinity%`. Test in Task 1.
5. The insight list shrinks (a transaction is deleted) while the card shows a high index. The index must clamp. Test in Task 5.

---

### Task 1: Insight model, ranking, and month comparisons

**Files:**
- Create: `lib/utils/insights.dart`
- Test: `test/utils/insights_test.dart`

**Interfaces:**
- Produces: `enum InsightKind { monthTrend, categoryChange, savingsPace, budgetPace, upcoming, unusualExpense, spendJump }`, `enum InsightTone { good, neutral, watch }`, `class Insight` (const constructor; fields `kind, tone, icon, title, message, route, score, category`), and `List<Insight> buildInsights({required List<TransactionModel> transactions, required List<RecurringTransactionModel> recurring, required List<DebtModel> debts, required double budgetOverall, required String currencySymbol, required DateTime now})`. Tasks 2-4 add rule functions to the `rules` list inside `buildInsights`.

- [ ] **Step 1: Write the failing tests**

Create `test/utils/insights_test.dart`:

```dart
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
```

- [ ] **Step 2: Run them and watch them fail**

Run: `flutter test test/utils/insights_test.dart`
Expected: FAIL to compile, because `package:expense_tracker/utils/insights.dart` does not exist.

- [ ] **Step 3: Implement**

Create `lib/utils/insights.dart`:

```dart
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
```

`categoryChange` iterates `before.keys` only, so a category with no baseline is never compared (Review Focus 4).

- [ ] **Step 4: Run and pass**

Run: `flutter test test/utils/insights_test.dart`
Expected: PASS (9 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/utils/insights.dart test/utils/insights_test.dart
git commit -m "feat(insights): insight model, ranking, month and category trends"
```

---

### Task 2: Pace and projection

**Files:**
- Modify: `lib/utils/insights.dart` (add two rules, register them in `rules`)
- Test: `test/utils/insights_test.dart`

**Interfaces:**
- Consumes: `Insight`, `_score`, `_inWindow`, `_daysIn`, `_sum`, `_Money`, and the `run` / `tx` / `kind` test helpers from Task 1.

- [ ] **Step 1: Write the failing tests**

Append inside `main()` of `test/utils/insights_test.dart`:

```dart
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
```

- [ ] **Step 2: Run and watch them fail**

Run: `flutter test test/utils/insights_test.dart`
Expected: the two new tests FAIL with `Null check operator used on a null value`, because no savingsPace / budgetPace insight exists yet.

- [ ] **Step 3: Implement**

In `buildInsights`, after `final expenses = …`, add `final income = transactions.where((t) => t.type == 'income').toList();`, and extend `rules`:

```dart
  final rules = <Insight?>[
    _monthTrend(expenses, today, money),
    _categoryChange(expenses, today, money),
    _savingsPace(expenses, income, today, money),
    _budgetPace(expenses, budgetOverall, today, money),
  ];
```

Append to the file:

```dart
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
```

- [ ] **Step 4: Run and pass**

Run: `flutter test test/utils/insights_test.dart`
Expected: PASS (11 tests). The earlier ranking test only has expense rows and no budget, so the new rules stay silent there.

- [ ] **Step 5: Commit**

```bash
git add lib/utils/insights.dart test/utils/insights_test.dart
git commit -m "feat(insights): savings and budget pace projections"
```

---

### Task 3: Upcoming money

**Files:**
- Modify: `lib/utils/insights.dart`
- Test: `test/utils/insights_test.dart`

**Interfaces:**
- Consumes: `RecurringTransactionModel.nextAfter(DateTime)`, `.isActive`, `.type`, `.endDate`, `.nextDueDate`, `.title`, `.amount`; `DebtModel.isPayLater`, `.isSettled`, `.nextDue`, `.nextInstallmentAmount`, `.person`.

- [ ] **Step 1: Write the failing test**

Add these imports to the top of `test/utils/insights_test.dart`:

```dart
import 'package:expense_tracker/models/debt_model.dart';
import 'package:expense_tracker/models/recurring_transaction_model.dart';
```

Append inside `main()`:

```dart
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
```

- [ ] **Step 2: Run and watch it fail**

Run: `flutter test test/utils/insights_test.dart`
Expected: the new test FAILS with `Null check operator used on a null value`.

- [ ] **Step 3: Implement**

Add `_upcoming(recurring, debts, today, money),` to `rules` after `_budgetPace(...)`, then append:

```dart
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
```

The expected total is 1,500 + 1,000 + 7 × 10 + 3,000 = 5,570. Names, deduplicated in order, are Netflix, VPS, Coffee, Koko, so the message ends "and 2 more".

- [ ] **Step 4: Run and pass**

Run: `flutter test test/utils/insights_test.dart`
Expected: PASS (12 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/utils/insights.dart test/utils/insights_test.dart
git commit -m "feat(insights): money due in the next 7 days"
```

---

### Task 4: Unusual spending and the cap

**Files:**
- Modify: `lib/utils/insights.dart`
- Test: `test/utils/insights_test.dart`

**Interfaces:**
- Consumes: the Task 1 helpers.

- [ ] **Step 1: Write the failing tests**

Append inside `main()`:

```dart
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
```

- [ ] **Step 2: Run and watch them fail**

Run: `flutter test test/utils/insights_test.dart`
Expected: the unusualExpense and spendJump tests FAIL with a null check. The cap test may already pass, because there are fewer than 5 rules so far. That is acceptable: it guards the cap after this task adds rules 6 and 7.

- [ ] **Step 3: Implement**

Add `_unusualExpense(expenses, today, money),` and `_spendJump(expenses, today),` to `rules`, then append:

```dart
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
```

`label` prefers last month's spelling ("VPS" over " vps "), which is what the spendJump test expects.

- [ ] **Step 4: Run and pass**

Run: `flutter test test/utils/insights_test.dart`
Expected: PASS (15 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/utils/insights.dart test/utils/insights_test.dart
git commit -m "feat(insights): unusual expenses and payment jumps"
```

---

### Task 5: Home shows insights

**Files:**
- Modify: `lib/widgets/rotating_tip.dart`
- Modify: `lib/screens/home_dashboard.dart` (`build` ~line 223-240, `_header` signature ~line 528, its call ~line 275, and the `RotatingTip(...)` call ~line 641)
- Test: `test/widgets/rotating_tip_test.dart`

**Interfaces:**
- Consumes: `Insight`, `InsightTone`, `buildInsights` (Tasks 1-4); `RecurringTransactionProvider.items`; `DebtProvider.debts`.
- Produces: `RotatingTip({Key? key, List<Insight> insights = const [], required ValueChanged<String> onOpen})`.

- [ ] **Step 1: Write the failing tests**

In `test/widgets/rotating_tip_test.dart`, replace `_host` and add the helpers and tests below. Keep both existing tests; they now pump `_host()`, which passes no insights.

```dart
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/insights.dart';
import 'package:expense_tracker/widgets/rotating_tip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

Widget _host(
        {bool reduceMotion = false,
        List<Insight> insights = const [],
        ValueChanged<String>? onOpen}) =>
    MaterialApp(
      theme: AppTheme.dark,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(
            body: RotatingTip(insights: insights, onOpen: onOpen ?? (_) {})),
      ),
    );

Insight _insight(String title, {String route = '/analytics'}) => Insight(
      kind: InsightKind.monthTrend,
      tone: InsightTone.good,
      icon: Symbols.trending_down_rounded,
      title: title,
      message: '$title message',
      route: route,
      score: 10,
    );
```

Append inside `main()`:

```dart
  testWidgets('shows an insight instead of a tip and opens its route',
      (tester) async {
    String? opened;
    await tester.pumpWidget(_host(
        insights: [_insight('Food is up 18%', route: '/budget_settings')],
        onOpen: (r) => opened = r));
    expect(find.text('Food is up 18%'), findsOneWidget);
    expect(find.text('Food is up 18% message'), findsOneWidget);
    expect(kTips.where((t) => find.text(t).evaluate().isNotEmpty), isEmpty);
    await tester.tap(find.byType(RotatingTip));
    expect(opened, '/budget_settings');
  });

  testWidgets('insights rotate in rank order and the index survives a shrink',
      (tester) async {
    final three = [_insight('A'), _insight('B'), _insight('C')];
    await tester.pumpWidget(_host(insights: three));
    expect(find.text('A'), findsOneWidget);
    await tester.pump(RotatingTip.interval);
    await tester.pumpAndSettle();
    await tester.pump(RotatingTip.interval);
    await tester.pumpAndSettle();
    expect(find.text('C'), findsOneWidget);
    await tester.pumpWidget(_host(insights: [_insight('Only')]));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Only'), findsOneWidget);
  });
```

- [ ] **Step 2: Run and watch them fail**

Run: `flutter test test/widgets/rotating_tip_test.dart`
Expected: FAIL to compile, because `RotatingTip` has no `insights` / `onOpen` parameters.

- [ ] **Step 3: Implement `RotatingTip`**

In `lib/widgets/rotating_tip.dart`, add `import '../utils/insights.dart';` and change the widget and its state:

```dart
class RotatingTip extends StatefulWidget {
  const RotatingTip({super.key, this.insights = const [], required this.onOpen});

  static const interval = Duration(seconds: 7);

  /// Ranked insights to rotate through; empty falls back to [kTips].
  final List<Insight> insights;

  /// Called with the route to open: the insight's, or `/analytics` for a tip.
  final ValueChanged<String> onOpen;

  @override
  State<RotatingTip> createState() => _RotatingTipState();
}

class _RotatingTipState extends State<RotatingTip> {
  final _random = Random();
  late int _index =
      widget.insights.isEmpty ? _random.nextInt(kTips.length) : 0;
  late final Timer _timer = Timer.periodic(RotatingTip.interval, (_) {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return;
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      return;
    }
    _next();
  });

  int get _count =>
      widget.insights.isEmpty ? kTips.length : widget.insights.length;

  @override
  void initState() {
    super.initState();
    _timer; // late final: starts the clock.
  }

  @override
  void didUpdateWidget(RotatingTip old) {
    super.didUpdateWidget(old);
    // Switching between tips and insights restarts the order; a shorter list
    // (a row deleted) must not leave the index past its end.
    if (old.insights.isEmpty != widget.insights.isEmpty) {
      _index = widget.insights.isEmpty ? _random.nextInt(kTips.length) : 0;
    } else if (_index >= _count) {
      _index = 0;
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  /// Insights go in rank order; tips go to any tip but the current one.
  void _next() {
    if (_count < 2) return;
    setState(() => _index = widget.insights.isEmpty
        ? (_index + 1 + _random.nextInt(_count - 1)) % _count
        : (_index + 1) % _count);
  }
```

In `build`:
- Derive the content:

```dart
    final insight = widget.insights.isEmpty ? null : widget.insights[_index];
    final message = insight?.message ?? kTips[_index];
    final tone = switch (insight?.tone) {
      InsightTone.good => colors.income,
      InsightTone.watch => colors.gold,
      _ => colors.lavender,
    };
```

- `Tappable`: `label: insight == null ? '$message Open analytics' : '${insight.title}. ${insight.message}'`, `onTap: () => widget.onOpen(insight?.route ?? '/analytics')`, and `customActions: _count < 2 ? null : {CustomSemanticsAction(label: insight == null ? 'Next tip' : 'Next insight'): _next}`.
- Bulb tile: background `tone.withValues(alpha: colors.isDark ? 0.22 : 0.10)`; icon `insight?.icon ?? Symbols.lightbulb_rounded`, coloured `tone`.
- The `AnimatedSwitcher` child becomes a `Column` keyed by `ValueKey('$_index$message')`. Use the same key in the `transitionBuilder` check, `child.key == ValueKey('$_index$message')`:

```dart
                  child: Column(
                    key: ValueKey('$_index$message'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (insight != null)
                        Text(insight.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary)),
                      Text(
                        message,
                        maxLines: insight == null ? 4 : 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(
                            fontSize: 12.5,
                            height: 1.35,
                            color: insight == null
                                ? colors.textPrimary
                                : colors.textSecondary),
                      ),
                    ],
                  ),
```

- The bulb's pop `TweenAnimationBuilder` key becomes `ValueKey('$_index$message')`.
- Update the class doc so it says the card rotates ranked insights when there are any, and generic tips otherwise.

- [ ] **Step 4: Wire Home**

In `lib/screens/home_dashboard.dart`:
- Import `'../utils/insights.dart'`.
- In `build`, after `overallBudget`:

```dart
    // What the money means, from data already held; tips fill in when the
    // history is too short (see lib/utils/insights.dart).
    final insights = buildInsights(
      transactions: txProvider.allTransactions,
      recurring: context.watch<RecurringTransactionProvider>().items,
      debts: context.watch<DebtProvider>().debts,
      budgetOverall: overallBudget ?? 0,
      currencySymbol: currencySymbol,
      now: DateTime.now(),
    );
```

- Change the `_header` signature to add `List<Insight> insights` as the last parameter. The call becomes `_header(context, picUrl, firstName, initials, insights)`.
- Replace `RotatingTip(onTap: () => _openTab(2, '/analytics'))` with `RotatingTip(insights: insights, onOpen: _openInsight)`.
- Add the method next to `_openTab`:

```dart
  /// Analytics and Activity are tabs; anything else is a pushed screen.
  void _openInsight(String route) {
    if (route == '/analytics') return _openTab(2, route);
    if (route == '/transactions_history') return _openTab(1, route);
    Navigator.pushNamed(context, route);
  }
```

- [ ] **Step 5: Run and pass**

Run: `flutter test test/widgets/rotating_tip_test.dart test/screens/`
Expected: PASS. The screen tests pump Home with empty providers, so the list is empty and tips show.

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/rotating_tip.dart lib/screens/home_dashboard.dart test/widgets/rotating_tip_test.dart
git commit -m "feat(home): rotate data insights in the tip card, tips as fallback"
```

---

### Task 6: Docs and full verification

**Files:**
- Modify: `CLAUDE.md`

- [ ] **Step 1: Document**

In CLAUDE.md's `/home_dashboard` row, replace the `RotatingTip` description, from "`RotatingTip` card (`lib/widgets/rotating_tip.dart`: a random `kTips` entry every 7s," through "tap opens Analytics)", with:

"`RotatingTip` card (`lib/widgets/rotating_tip.dart`): rotates the ranked insights from `buildInsights` every 7s in rank order, each a bold title plus message with the bulb tinted by tone (good `income`, watch `gold`, neutral `lavender`); a tap opens the insight's route (Analytics / Activity switch tabs). With no insights, it shows a random `kTips` entry instead. Old card fades up and out, the new one rises in, the bulb pops. It holds still while the tab is hidden, under reduced motion or with a screen reader, which gets a "Next insight" / "Next tip" action."

Add a section after "### Notifications":

```markdown
### Insights

`buildInsights()` (`lib/utils/insights.dart`) turns data the providers already
hold into at most five ranked `Insight`s; nothing is stored, like
`buildAlerts`. Seven rules: month vs the same days of last month
(`monthTrend`, `categoryChange`), `savingsPace` and `budgetPace` projections,
`upcoming` (recurring expenses plus pay-later installments due in the next 7
days), `unusualExpense` (≥ 3× the category's 90-day median, ≥ 5 samples) and
`spendJump` (a title up ≥ 20% on last month). Transfers never count; tones are
good / neutral / watch, never red; budget pace stays silent at ≥ 80% because
the bell covers it. Ranking: watch > neutral > good, one insight per category.
Home's `RotatingTip` shows them; the Analytics Overview will reuse the list.
Spec: `docs/superpowers/specs/2026-10-05-insight-engine-design.md`.
```

- [ ] **Step 2: Verify**

Run: `flutter analyze` then `flutter test`
Expected: "No issues found!" and "All tests passed!".

- [ ] **Step 3: Commit**

```bash
git add CLAUDE.md
git commit -m "docs: insight engine"
```
