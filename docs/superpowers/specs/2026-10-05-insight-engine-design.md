# Insight engine — design

Sub-project 2 of 7 in the "Quiet Luxury Finance UI" redesign. It adds the
"intelligence layer" from the brief: Costly tells the user what their money
means, not only what it is. This sub-project builds the engine and shows its
output in the existing Home tip card. Home's new layout (sub-project 3) and
the Analytics Overview (sub-project 5) reuse the same output later.

## Decisions

1. **Insights replace tips.** The Home card rotates through real insights;
   when there are none (new user, too little history) it falls back to the
   generic `kTips`.
2. **All four insight families** are in scope: month vs last month, pace and
   projection, upcoming money, unusual spending.
3. **Pure function, no state.** `buildInsights(...)` in
   `lib/utils/insights.dart`, the same shape as `buildAlerts` in
   `lib/utils/alerts.dart`: computed from data the providers already hold,
   nothing stored, always current, tested with plain lists.

## Data model

```dart
enum InsightKind { monthTrend, categoryChange, savingsPace, budgetPace,
                   upcoming, unusualExpense, spendJump }
enum InsightTone { good, neutral, watch }   // never red: red means over budget

class Insight {
  final InsightKind kind;
  final InsightTone tone;
  final IconData icon;
  final String title;     // "Food is up 18%"
  final String message;   // "Rs 8,420 so far vs Rs 7,130 by this day in September."
  final String route;     // where a tap goes
  final double score;     // ranking
  final String? category; // for de-duplication; null when not category-bound
}

List<Insight> buildInsights({
  required List<TransactionModel> transactions,   // allTransactions, not month-filtered
  required List<RecurringTransactionModel> recurring,
  required List<DebtModel> debts,
  required double budgetOverall,                  // 0 = no budget set
  required String currencySymbol,
  required DateTime now,
});
```

Amounts are formatted with the existing `AppMoneyFormat.currency(symbol,
value, decimalDigits: 0)`. Transfers (`type == 'transfer'`) never count.

## Rules

"Window" means from the 1st of a month up to and including day *d*, where
*d* is today's day of the month. Last month's window ends on
`min(d, last day of last month)`.

| Rule | Fires when | Tone | Route | Example |
|---|---|---|---|---|
| monthTrend | `d ≥ 3`; last month's window spend > 0; \|change\| ≥ 5% | down → good; up ≥ 10% → watch; otherwise neutral | `/analytics` | "You've spent Rs 46,300 so far, 6% less than by this day in September." |
| categoryChange | `d ≥ 3`; per expense category, this window vs last window; largest increase with change ≥ 15% **and** difference ≥ 5% of last month's window total | increase → watch; if no increase qualifies, the largest qualifying decrease → good | `/analytics` | "Food is up 18%: Rs 8,420 so far vs Rs 7,130 by this day in September." |
| savingsPace | `d ≥ 7`; income this month > 0; projected spend = spent ÷ d × days in month | income − projected > 0 → good; otherwise watch | `/analytics` | "On track to save Rs 18,200 this month." / "Spending is on pace to pass this month's income by Rs 3,100." |
| budgetPace | `budgetOverall > 0`; spent < 80% of budget; `d ≥ 5`; same projection | projected > budget → watch ("around the Nth", N = ceil(budget ÷ daily rate), capped at the month's last day); projected ≤ 80% of budget → good | `/budget_settings` | "At this pace you'll pass your budget around the 24th." / "On pace to finish Rs 6,000 under budget." |
| upcoming | Active **expense** recurring templates with a due date from today through today + 6, plus unsettled pay-later plans whose `nextDue` is in that range (amount `nextInstallmentAmount`); total > 0 | neutral | `/recurring_transactions` | "Rs 12,450 due in the next 7 days: Netflix, VPS and 1 more." |
| unusualExpense | An expense dated in the last 7 days (today included) whose amount ≥ 3× the median of the same category's expenses over the 90 days before it, with ≥ 5 such earlier expenses; the largest ratio wins | watch | `/transactions_history` | "Rs 6,000 on Shopping (Shoes), about 3× your usual." |
| spendJump | A title (trimmed, case-insensitive) with expenses both last month (whole month) and this month; this month's total ≥ 20% above last month's | watch | `/transactions_history` | "VPS spending is up 24% this month." |

Recurring due dates within the 7-day range come from the template's
`nextDueDate` stepped forward by its own frequency (the model's existing
date logic), so a template already booked today, whose next due date has
moved on, is not counted twice. Pay-later plans use `nextDue` and
`nextInstallmentAmount`, never `dueDate` (CLAUDE.md rule).

## Ranking and limits

- `score = toneWeight × 10 + min(magnitude, 9)` with toneWeight watch 3,
  neutral 2, good 1, and magnitude the rule's relative size (e.g. percent
  change ÷ 10, or the unusual ratio).
- When two insights carry the same `category`, only the higher score stays.
- Sorted by score, highest first; at most 5 returned.
- No history means no insights; the caller falls back to tips.
- An insight never duplicates a bell alert: budget pace stays silent at 80%
  or more because the bell already reports it.

## Home

- `RotatingTip` takes `insights: List<Insight>` and `onOpen:
  ValueChanged<String>` (was `onTap: VoidCallback`).
  - With insights, it rotates through them (same 7s timer, animation and
    pauses); each card shows a bold title and the message (up to 3 lines);
    the icon tile tints by tone: good `income`, watch `gold`, neutral
    `lavender`; a tap calls `onOpen(insight.route)`.
  - With none, it shows `kTips` exactly as today and a tap calls
    `onOpen('/analytics')`.
  - Screen-reader label "title. message"; the custom action reads "Next
    insight" (or "Next tip" when showing tips).
  - When the list changes, the current index is clamped to stay in range.
- Home's header computes `buildInsights` from `TransactionProvider.
  allTransactions`, `RecurringTransactionProvider`'s templates,
  `DebtProvider.debts`, the overall budget and the currency symbol, with
  `DateTime.now()`. `onOpen` switches tab for `/analytics` and
  `/transactions_history` (via `TabSwitcher`) and pushes the named route
  otherwise. No cache: one pass per Home rebuild, which already follows
  every transaction change.

## Testing

- `test/utils/insights_test.dart`: each rule fires on a crafted dataset and
  stays silent just under its threshold; transfers are ignored; the window
  clamps to the last day of a shorter month; pay-later uses `nextDue` /
  `nextInstallmentAmount`; budget pace is silent at ≥ 80%; empty history
  gives an empty list; ranking orders watch > neutral > good and caps at 5;
  a duplicate category keeps only the higher score.
- `test/widgets/rotating_tip_test.dart`: shows an insight's title and
  message; an empty list falls back to tips; a tap passes the route; the
  index stays valid when the list shrinks.
- `flutter analyze` clean; full suite green, including the 1x / 2x layout
  tests.

## Out of scope

The Analytics Overview's use of insights (sub-project 5), notifications for
insights, storing or syncing insights, and per-wallet insights.
