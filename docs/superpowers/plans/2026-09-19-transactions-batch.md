# Transactions Batch Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign Add Expense, Add Income, Edit Transaction, Transactions History, Income List and Expense List on the shared design system, collapsing the three near-duplicate form screens into one `TransactionForm` and the list screens onto shared list widgets.

**Architecture:** Presentation-only shared widgets in `lib/widgets/{inputs,feedback,layout,money,transactions}/`. `TransactionForm` is callback-driven (no provider access) so it is testable without Firebase; `TransactionFormHost` wires providers. Screens become thin wrappers that keep their routes, constructors, provider calls and toast strings.

**Tech Stack:** Flutter, `provider`, `intl`, existing `AppColors`/`AppTypography`/`AppSpacing` tokens. Flutter SDK is at `C:\flutter\bin` (`export PATH="$PATH:/c/flutter/bin"` in bash).

**Spec:** `docs/superpowers/specs/2026-09-19-transactions-batch-design.md` (design), `docs/design/costly-redesign-prompt.md` sections 4-10 (visual system).

## Global Constraints

- Colors only via `context.colors` (`AppColors`). No `Color(0x...)` literals in touched files (category data colors stored as ints in `kColorPool`/Firestore are data, not styling).
- Text styles only from `AppTypography`; no `fontSize:` overrides in touched files.
- Spacing/radius from `AppSpacing`/`AppRadius`.
- Every tappable control has a hit area of at least 48x48dp. The `GestureDetector`/`InkWell` must be the OUTER widget wrapping the sized box (`Center` never grows its child, so `Center(child: GestureDetector(...))` does not enlarge a tap area).
- Money strings use `AppMoneyFormat.currency(symbol, value)` = `NumberFormat.currency(symbol: '$symbol ', decimalDigits: 2)`, identical to the untouched screens. In tests assert amounts with `find.textContaining('42.50')`-style checks, never hand-computed full strings; confirm any exact string from real test output.
- Income is green, expense is red, always paired with `+`/`−`.
- Widget tests that pump `AppTheme` must use `testWidgets` (google_fonts leaks an async error in bare `test()`).
- Preserve routes, route arguments, provider method calls, toast strings and screen constructors.
- Imports use package name `expense_tracker`.
- After each task: `flutter analyze <touched files>` shows 0 issues, and the task's tests pass with real output pasted.
- Known pre-existing failure: `test/widget_test.dart` "App smoke test" (Firebase init) until the smoke-test repair task.

## File Structure

```
lib/theme/app_theme.dart                      // modify: full ColorScheme mapping
lib/theme/app_typography.dart                 // modify: + labelLarge, bodySmall
lib/widgets/feedback/app_button.dart          // modify: disabled contrast, token font
lib/widgets/feedback/confirm_dialog.dart      // create
lib/widgets/money/money_text.dart             // modify: AppMoneyFormat.currency
lib/widgets/money/balance_hero_card.dart      // modify: currency helper, drop month-stepper params
lib/widgets/money/date_group_header.dart      // create
lib/widgets/progress/progress_bar_with_label.dart // modify: currency helper
lib/widgets/layout/app_bottom_sheet.dart      // create
lib/widgets/floating_nav_bar.dart             // modify: kFloatingNavBarClearance const
lib/widgets/inputs/segmented_toggle.dart      // create
lib/widgets/inputs/search_field.dart          // create
lib/widgets/inputs/filter_chip_row.dart       // create
lib/widgets/inputs/active_filter_banner.dart  // create
lib/widgets/inputs/amount_input.dart          // create
lib/widgets/inputs/date_field.dart            // create
lib/widgets/inputs/category_selector.dart     // create (+ CategoryOption)
lib/widgets/inputs/category_editor_sheet.dart // create
lib/widgets/tag_input_field.dart              // modify in place (same API)
lib/utils/top_toast.dart                      // modify: token colors
lib/utils/transaction_grouping.dart           // create (DayGroup, groupByDay)
lib/widgets/transactions/transaction_form.dart        // create
lib/widgets/transactions/transaction_form_host.dart   // create
lib/widgets/transactions/transaction_grouped_sliver.dart // create
lib/screens/add_expense.dart, add_income.dart, edit_transaction.dart // rewrite as thin wrappers
lib/screens/transaction_type_list_screen.dart // create (shared income/expense list)
lib/screens/income_list_screen.dart, expense_list_screen.dart // rewrite as thin wrappers
lib/screens/transactions_history.dart         // rewrite
test/...                                       // mirrors lib
```

---

## Task 1: Full ColorScheme mapping

**Files:** Modify `lib/theme/app_theme.dart`; Test `test/theme/app_theme_test.dart`

**Why:** the 8 untouched screens read `onSurface`, `surfaceContainerLow/High/Highest`, `error`, `outline`, `outlineVariant`; today these are seed-generated tones. Mapping keeps cards visible on a white `surface` (containers map to `surfaceVariant`).

- [ ] **Step 1: Add the failing test** to `test/theme/app_theme_test.dart` (keep existing tests):

```dart
  testWidgets('ColorScheme is mapped from AppColors tokens', (tester) async {
    final light = AppTheme.light.colorScheme;
    final c = AppColors.light();
    expect(light.onSurface, c.textPrimary);
    expect(light.onSurfaceVariant, c.textSecondary);
    expect(light.surfaceContainerLow, c.surfaceVariant);
    expect(light.surfaceContainerHighest, c.surfaceVariant);
    expect(light.error, c.danger);
    expect(light.outline, c.border);
    expect(light.outlineVariant, c.border);
    expect(light.primaryContainer, c.primaryContainer);
    final dark = AppTheme.dark.colorScheme;
    expect(dark.onSurface, AppColors.dark().textPrimary);
    expect(dark.surface, AppColors.dark().surface);
  });
```

- [ ] **Step 2: Run** `flutter test test/theme/app_theme_test.dart` — expect the new test to FAIL.

- [ ] **Step 3: Replace `_build` in `lib/theme/app_theme.dart`:**

```dart
  static ThemeData _build(AppColors c, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: c.primary, brightness: brightness).copyWith(
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.primaryContainer,
      onPrimaryContainer: c.primary,
      secondary: c.accent,
      onSecondary: c.onPrimary,
      secondaryContainer: c.accentContainer,
      surface: c.surface,
      onSurface: c.textPrimary,
      onSurfaceVariant: c.textSecondary,
      surfaceContainerLowest: c.surface,
      surfaceContainerLow: c.surfaceVariant,
      surfaceContainer: c.surfaceVariant,
      surfaceContainerHigh: c.surfaceVariant,
      surfaceContainerHighest: c.surfaceVariant,
      error: c.danger,
      onError: c.onPrimary,
      outline: c.border,
      outlineVariant: c.border,
    );
    return ThemeData(
      brightness: brightness,
      useMaterial3: true,
      scaffoldBackgroundColor: c.background,
      colorScheme: scheme,
      textTheme: AppTypography.textTheme(brightness),
      extensions: [c],
    );
  }
```

- [ ] **Step 4: Run** `flutter test test/theme/app_theme_test.dart` — PASS. Run `flutter analyze lib/theme` — 0 issues.
- [ ] **Step 5: Commit** `git add lib/theme/app_theme.dart test/theme/app_theme_test.dart && git commit -m "feat: map full ColorScheme from AppColors tokens"`

---

## Task 2: AppButton disabled contrast and typography tokens

**Files:** Modify `lib/theme/app_typography.dart`, `lib/widgets/feedback/app_button.dart`; Test `test/widgets/feedback/app_button_test.dart`

**Interfaces — Produces:** `AppTypography.labelLarge` (15/600), `AppTypography.bodySmall` (12/400).

- [ ] **Step 1: Add failing tests** to `test/widgets/feedback/app_button_test.dart`:

```dart
  testWidgets('disabled outline button dims its label', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: Column(children: [
          AppButton(label: 'Off', variant: AppButtonVariant.outline, onPressed: null),
          AppButton(label: 'On', variant: AppButtonVariant.outline, onPressed: _noop),
        ]),
      ),
    ));
    final off = tester.widget<Text>(find.text('Off')).style!.color!;
    final on = tester.widget<Text>(find.text('On')).style!.color!;
    expect(off.a, lessThan(on.a));
  });
```
and at file bottom: `void _noop() {}`.

- [ ] **Step 2: Run** the test file — new test FAILS.
- [ ] **Step 3: In `app_typography.dart` add** after `labelMedium`:

```dart
  static TextStyle get labelLarge =>
      _base.copyWith(fontSize: 15, fontWeight: FontWeight.w600);
  static TextStyle get bodySmall =>
      _base.copyWith(fontSize: 12, fontWeight: FontWeight.w400);
```
- [ ] **Step 4: In `app_button.dart`:** compute `final labelColor = onPressed == null ? fg.withValues(alpha: 0.5) : fg;` (loading keeps `fg` for the spinner), use `labelColor` for the icon and the label, and replace `AppTypography.labelMedium.copyWith(color: fg, fontSize: 15)` with `AppTypography.labelLarge.copyWith(color: labelColor)`.
- [ ] **Step 5: Run** `flutter test test/widgets/feedback/app_button_test.dart` PASS; `grep -n "fontSize:" lib/widgets/feedback/app_button.dart` prints nothing; analyze 0 issues.
- [ ] **Step 6: Commit** `git commit -m "feat: dim disabled AppButton labels, add labelLarge/bodySmall tokens"`

---

## Task 3: Shared currency formatter

**Files:** Modify `lib/widgets/money/money_text.dart`, `balance_hero_card.dart`, `lib/widgets/progress/progress_bar_with_label.dart`; Test `test/widgets/money/money_text_test.dart`

**Interfaces — Produces:** `AppMoneyFormat.currency(String symbol, double value, {int decimalDigits = 2}) -> String`.

- [ ] **Step 1: Add failing test** to `money_text_test.dart` (bare `test()` is fine, no theme):

```dart
  test('currency helper groups thousands and spaces the symbol', () {
    expect(AppMoneyFormat.currency('Rs', 1234567.5), 'Rs 1,234,567.50');
    expect(AppMoneyFormat.currency('\$', 42, decimalDigits: 0), '\$ 42');
  });
```
- [ ] **Step 2: Run** — FAILS (method missing). If the exact expected strings differ from real output in any way other than a bug, correct the test from the real output and note it in the report.
- [ ] **Step 3: Add to `AppMoneyFormat`:**

```dart
  static String currency(String symbol, double value, {int decimalDigits = 2}) =>
      NumberFormat.currency(symbol: '$symbol ', decimalDigits: decimalDigits).format(value);
```
- [ ] **Step 4:** In `MoneyText`, `BalanceHeroCard` (balance line) and `ProgressBarWithLabel` ("Over by" caption, `decimalDigits: 0`) replace each local `NumberFormat.currency(...)` call with `AppMoneyFormat.currency(...)`. Remove now-unused `intl` imports. `MoneyText` keeps its separate sign prefix.
- [ ] **Step 5: Run** `flutter test test/widgets/money test/widgets/progress` — all PASS (no expectation should need changing; if one does, the change is a bug, investigate). Analyze 0 issues.
- [ ] **Step 6: Commit** `git commit -m "refactor: single AppMoneyFormat.currency helper"`

---

## Task 4: BalanceHeroCard cleanup

**Files:** Modify `lib/widgets/money/balance_hero_card.dart`; Test `test/widgets/money/balance_hero_card_test.dart`

Home builds its own month stepper, so the card's `onPrevMonth`/`onNextMonth` are unusable dead API.

- [ ] **Step 1:** Delete the `onPrevMonth`/`onNextMonth` constructor parameters, fields, and the two `IconButton`s and their `if` guards in the label row; the label `Text` keeps `textAlign: TextAlign.start` and stays `Expanded`. `monthLabel` stays.
- [ ] **Step 2:** `grep -rn "onPrevMonth\|onNextMonth" lib test` prints nothing.
- [ ] **Step 3: Run** `flutter test test/widgets/money/balance_hero_card_test.dart` PASS; `flutter analyze lib/widgets/money lib/screens/home_dashboard.dart` 0 issues.
- [ ] **Step 4: Commit** `git commit -m "refactor: remove unused month stepper params from BalanceHeroCard"`

---

## Task 5: SegmentedToggle

**Files:** Create `lib/widgets/inputs/segmented_toggle.dart`; Test `test/widgets/inputs/segmented_toggle_test.dart`

**Interfaces — Produces:** `SegmentOption<T>(T value, String label)`, `SegmentedToggle<T>({required List<SegmentOption<T>> options, required T value, required ValueChanged<T> onChanged})`.

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/segmented_toggle.dart';

void main() {
  testWidgets('tapping a segment reports its value; toggle is 48dp tall', (tester) async {
    String? picked;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SegmentedToggle<String>(
          options: const [SegmentOption('expense', 'Expense'), SegmentOption('income', 'Income')],
          value: 'expense',
          onChanged: (v) => picked = v,
        ),
      ),
    ));
    expect(tester.getSize(find.byType(SegmentedToggle<String>)).height, greaterThanOrEqualTo(48));
    await tester.tap(find.text('Income'));
    expect(picked, 'income');
  });
}
```
- [ ] **Step 2: Run** — FAILS (file missing).
- [ ] **Step 3: Implement:**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class SegmentOption<T> {
  const SegmentOption(this.value, this.label);
  final T value;
  final String label;
}

class SegmentedToggle<T> extends StatelessWidget {
  const SegmentedToggle({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<SegmentOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final n = options.length;
    final index = options.indexWhere((o) => o.value == value).clamp(0, n - 1);
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: n == 1 ? Alignment.center : Alignment(-1 + 2 * index / (n - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final o in options)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(o.value),
                    child: Center(
                      child: Text(
                        o.label,
                        style: AppTypography.labelMedium.copyWith(
                          color: o.value == value ? colors.primary : colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
```
- [ ] **Step 4: Run** test PASS; `flutter analyze lib/widgets/inputs/segmented_toggle.dart` 0; `grep -nE "Color\(0x|fontSize:" lib/widgets/inputs/segmented_toggle.dart` prints nothing.
- [ ] **Step 5: Commit** `git commit -m "feat: add SegmentedToggle"`

---

## Task 6: DateGroupHeader and day grouping

**Files:** Create `lib/widgets/money/date_group_header.dart`, `lib/utils/transaction_grouping.dart`; Test `test/widgets/money/date_group_header_test.dart`, `test/utils/transaction_grouping_test.dart`

**Interfaces — Produces:** `DateGroupHeader({required DateTime date, required double net, String currencySymbol = '\$', bool useRelativeLabels = true})`; `DayGroup(DateTime day, List<TransactionModel> items)` with `double get net`; `List<DayGroup> groupByDay(List<TransactionModel> sortedDescending)`.

- [ ] **Step 1: Failing tests.**

`test/utils/transaction_grouping_test.dart`:
```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/utils/transaction_grouping.dart';

TransactionModel tx(String id, String type, double amount, DateTime date) => TransactionModel(
    id: id, userId: 'u', title: id, amount: amount, type: type, category: 'Food', date: date);

void main() {
  test('groups consecutive same-day transactions and nets income minus expense', () {
    final groups = groupByDay([
      tx('a', 'income', 100, DateTime(2026, 3, 14, 18)),
      tx('b', 'expense', 30, DateTime(2026, 3, 14, 9)),
      tx('c', 'expense', 5, DateTime(2026, 3, 13, 12)),
    ]);
    expect(groups.length, 2);
    expect(groups[0].items.length, 2);
    expect(groups[0].net, 70);
    expect(groups[1].net, -5);
    expect(groups[0].day, DateTime(2026, 3, 14));
  });
}
```
`test/widgets/money/date_group_header_test.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/date_group_header.dart';

void main() {
  testWidgets('older dates show weekday label and signed net', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: DateGroupHeader(date: DateTime(2026, 3, 14), net: -5)),
    ));
    expect(find.text('Sat, 14 Mar'), findsOneWidget);
    expect(find.textContaining('5.00'), findsOneWidget);
  });

  testWidgets('today shows Today', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: DateGroupHeader(date: DateTime.now(), net: 10)),
    ));
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('relative labels can be disabled', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: DateGroupHeader(date: DateTime.now(), net: 10, useRelativeLabels: false)),
    ));
    expect(find.text('Today'), findsNothing);
  });
}
```
- [ ] **Step 2: Run** both — FAIL.
- [ ] **Step 3: Implement `lib/utils/transaction_grouping.dart`:**

```dart
import '../models/transaction_model.dart';

class DayGroup {
  DayGroup(this.day, this.items);
  final DateTime day;
  final List<TransactionModel> items;

  double get net => items.fold(0.0, (s, t) => t.type == 'income' ? s + t.amount : s - t.amount);
}

List<DayGroup> groupByDay(List<TransactionModel> sortedDescending) {
  final out = <DayGroup>[];
  for (final t in sortedDescending) {
    final d = DateTime(t.date.year, t.date.month, t.date.day);
    if (out.isNotEmpty && out.last.day == d) {
      out.last.items.add(t);
    } else {
      out.add(DayGroup(d, [t]));
    }
  }
  return out;
}
```
- [ ] **Step 4: Implement `date_group_header.dart`:**

```dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';

class DateGroupHeader extends StatelessWidget {
  const DateGroupHeader({
    super.key,
    required this.date,
    required this.net,
    this.currencySymbol = '\$',
    this.useRelativeLabels = true,
  });

  final DateTime date;
  final double net;
  final String currencySymbol;
  final bool useRelativeLabels;

  String get _label {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (useRelativeLabels && day == today) return 'Today';
    if (useRelativeLabels && day == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('EEE, d MMM').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(_label, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
          MoneyText(
            amount: net,
            type: net >= 0 ? MoneyType.income : MoneyType.expense,
            size: MoneySize.body,
            currencySymbol: currencySymbol,
          ),
        ],
      ),
    );
  }
}
```
- [ ] **Step 5: Run** both test files PASS; analyze 0; grep for hex/fontSize prints nothing.
- [ ] **Step 6: Commit** `git commit -m "feat: add DateGroupHeader and groupByDay"`

---

## Task 7: ConfirmDialog

**Files:** Create `lib/widgets/feedback/confirm_dialog.dart`; Test `test/widgets/feedback/confirm_dialog_test.dart`

**Interfaces — Produces:** `Future<bool> showConfirmDialog(BuildContext, {required String title, required String message, String confirmLabel = 'Confirm', String cancelLabel = 'Cancel', bool destructive = false})` (returns false on dismiss); `ConfirmDialog` widget.

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/confirm_dialog.dart';

void main() {
  Future<bool?> open(WidgetTester tester, {required bool tapConfirm}) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await showConfirmDialog(
              context,
              title: 'Delete category',
              message: 'Really delete?',
              confirmLabel: 'Delete',
              destructive: true,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Delete category'), findsOneWidget);
    expect(find.text('Really delete?'), findsOneWidget);
    await tester.tap(find.text(tapConfirm ? 'Delete' : 'Cancel'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('confirm returns true', (tester) async {
    expect(await open(tester, tapConfirm: true), isTrue);
  });

  testWidgets('cancel returns false', (tester) async {
    expect(await open(tester, tapConfirm: false), isFalse);
  });
}
```
- [ ] **Step 2: Run** — FAILS.
- [ ] **Step 3: Implement:**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'app_button.dart';

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      destructive: destructive,
    ),
  );
  return result ?? false;
}

class ConfirmDialog extends StatelessWidget {
  const ConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmLabel = 'Confirm',
    this.cancelLabel = 'Cancel',
    this.destructive = false,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Dialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTypography.titleMedium.copyWith(color: colors.textPrimary)),
            const SizedBox(height: AppSpacing.sm),
            Text(message, style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
            const SizedBox(height: AppSpacing.xxl),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: cancelLabel,
                    variant: AppButtonVariant.outline,
                    size: AppButtonSize.medium,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppButton(
                    label: confirmLabel,
                    variant: destructive ? AppButtonVariant.destructive : AppButtonVariant.primary,
                    size: AppButtonSize.medium,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
```
- [ ] **Step 4: Run** PASS; analyze 0; grep clean.
- [ ] **Step 5: Commit** `git commit -m "feat: add ConfirmDialog"`

---

## Task 8: AppBottomSheet

**Files:** Create `lib/widgets/layout/app_bottom_sheet.dart`; Test `test/widgets/layout/app_bottom_sheet_test.dart`

**Interfaces — Produces:** `Future<T?> showAppBottomSheet<T>(BuildContext, {required String title, String? subtitle, required Widget child, Widget? action})`.

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/layout/app_bottom_sheet.dart';

void main() {
  testWidgets('shows title, body and action; returns popped value', (tester) async {
    String? result;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await showAppBottomSheet<String>(
              context,
              title: 'Sheet title',
              subtitle: 'Sheet subtitle',
              child: const Text('body text'),
              action: Builder(
                builder: (ctx) => TextButton(
                  onPressed: () => Navigator.of(ctx).pop('done'),
                  child: const Text('go'),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Sheet title'), findsOneWidget);
    expect(find.text('Sheet subtitle'), findsOneWidget);
    expect(find.text('body text'), findsOneWidget);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(result, 'done');
  });
}
```
- [ ] **Step 2: Run** — FAILS.
- [ ] **Step 3: Implement:**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

Future<T?> showAppBottomSheet<T>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required Widget child,
  Widget? action,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
    ),
    builder: (ctx) {
      final colors = ctx.colors;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppSpacing.md),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, AppSpacing.lg, AppSpacing.xxl, AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTypography.titleMedium.copyWith(color: colors.textPrimary)),
                  if (subtitle != null)
                    Text(subtitle, style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
                child: child,
              ),
            ),
            if (action != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, AppSpacing.lg, AppSpacing.xxl, AppSpacing.xxl),
                child: action,
              ),
          ],
        ),
      );
    },
  );
}
```
- [ ] **Step 4: Run** PASS; analyze 0; grep clean.
- [ ] **Step 5: Commit** `git commit -m "feat: add AppBottomSheet"`

---

## Task 9: Restyle `showTopToast` with tokens

**Files:** Modify `lib/utils/top_toast.dart`; Test `test/utils/top_toast_test.dart`

`showTopToast(BuildContext, String, {bool isError = false})` keeps its exact signature (used by every screen).

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/top_toast.dart';

void main() {
  testWidgets('toast uses theme danger color for errors and primary otherwise', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: Column(children: [
            TextButton(onPressed: () => showTopToast(context, 'Saved ok'), child: const Text('ok')),
            TextButton(onPressed: () => showTopToast(context, 'Boom', isError: true), child: const Text('err')),
          ]),
        ),
      ),
    ));
    final colors = AppColors.light();

    await tester.tap(find.text('ok'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Saved ok'), findsOneWidget);
    var box = tester.widget<Container>(find.ancestor(of: find.text('Saved ok'), matching: find.byType(Container)).first);
    expect((box.decoration as BoxDecoration).color, colors.primary);

    await tester.tap(find.text('err'));
    await tester.pump(const Duration(milliseconds: 400));
    box = tester.widget<Container>(find.ancestor(of: find.text('Boom'), matching: find.byType(Container)).first);
    expect((box.decoration as BoxDecoration).color, colors.danger);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 400));
  });
}
```
- [ ] **Step 2: Run** — FAILS (old code uses hardcoded `Color(0xFF5D3891)` / `Colors.red.shade600`; the error toast also has a stale-overlay quirk if a second toast replaces the first — if the test fails for that reason, dispatch the two taps in separate `testWidgets` cases instead and note it).
- [ ] **Step 3: Edit `_TopToastWidgetState.build`:** read the file first, keep the animation/controller/dismiss logic untouched, and replace only the styling:
  - `final colors = context.colors;` (add `import '../theme/app_colors.dart';`, `'../theme/app_spacing.dart'`, `'../theme/app_typography.dart'`)
  - `bgColor = widget.isError ? colors.danger : colors.primary`
  - `Positioned(top: topPadding + AppSpacing.md, left: AppSpacing.xxl, right: AppSpacing.xxl, ...)`
  - container `padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md)`, `borderRadius: BorderRadius.circular(AppRadius.md)`, same `boxShadow` with `bgColor`
  - icon and text color `colors.onPrimary`; message style `AppTypography.labelMedium.copyWith(color: colors.onPrimary)`
  - close control: `GestureDetector(behavior: HitTestBehavior.opaque, onTap: <existing dismiss>, child: SizedBox(width: 48, height: 48, child: Center(child: Icon(Icons.close, color: colors.onPrimary.withValues(alpha: 0.7), size: 18))))`
- [ ] **Step 4: Run** test PASS. `grep -nE "Color\(0x|Colors\.|fontSize:" lib/utils/top_toast.dart` prints nothing. `flutter analyze lib/utils/top_toast.dart` 0.
- [ ] **Step 5: Commit** `git commit -m "feat: restyle toast with theme tokens"`

---

## Task 10: SearchField

**Files:** Create `lib/widgets/inputs/search_field.dart`; Test `test/widgets/inputs/search_field_test.dart`

**Interfaces — Produces:** `SearchField({required TextEditingController controller, String hint = 'Search', ValueChanged<String>? onChanged})`.

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/search_field.dart';

void main() {
  testWidgets('typing reports changes; clear button empties the field', (tester) async {
    final controller = TextEditingController();
    final changes = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: SearchField(controller: controller, hint: 'Search income', onChanged: changes.add)),
    ));
    expect(find.text('Search income'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsNothing);

    await tester.enterText(find.byType(TextField), 'coffee');
    await tester.pump();
    expect(changes.last, 'coffee');
    expect(find.byIcon(Icons.close), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(controller.text, '');
    expect(changes.last, '');
  });
}
```
- [ ] **Step 2: Run** — FAILS.
- [ ] **Step 3: Implement:**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    this.hint = 'Search',
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        children: [
          const SizedBox(width: AppSpacing.lg),
          Icon(Icons.search, color: colors.textSecondary, size: 20),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: AppTypography.bodyLarge.copyWith(color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: AppTypography.bodyLarge.copyWith(color: colors.textDisabled),
                border: InputBorder.none,
                isCollapsed: true,
              ),
            ),
          ),
          ListenableBuilder(
            listenable: controller,
            builder: (context, _) => controller.text.isEmpty
                ? const SizedBox(width: AppSpacing.lg)
                : IconButton(
                    tooltip: 'Clear search',
                    icon: Icon(Icons.close, color: colors.textSecondary, size: 18),
                    onPressed: () {
                      controller.clear();
                      onChanged?.call('');
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
```
- [ ] **Step 4: Run** PASS; analyze 0; grep hex/fontSize clean.
- [ ] **Step 5: Commit** `git commit -m "feat: add SearchField"`

---

## Task 11: FilterChipRow

**Files:** Create `lib/widgets/inputs/filter_chip_row.dart`; Test `test/widgets/inputs/filter_chip_row_test.dart`

**Interfaces — Produces:** `FilterChipRow({required List<String> labels, required int selectedIndex, required ValueChanged<int> onSelected})`.

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/filter_chip_row.dart';

void main() {
  testWidgets('tapping a chip reports its index; chips are at least 48dp tall', (tester) async {
    int? picked;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: FilterChipRow(labels: const ['All', 'Expenses', 'Income'], selectedIndex: 0, onSelected: (i) => picked = i),
      ),
    ));
    final hit = tester.getSize(find.ancestor(of: find.text('Income'), matching: find.byType(GestureDetector)).first);
    expect(hit.height, greaterThanOrEqualTo(48));
    await tester.tap(find.text('Income'));
    expect(picked, 2);
  });
}
```
- [ ] **Step 2: Run** — FAILS.
- [ ] **Step 3: Implement:**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class FilterChipRow extends StatelessWidget {
  const FilterChipRow({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelected(i),
                child: SizedBox(
                  height: 48,
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: i == selectedIndex ? colors.primary : colors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(color: i == selectedIndex ? colors.primary : colors.border),
                      ),
                      child: Text(
                        labels[i],
                        style: AppTypography.labelMedium.copyWith(
                          color: i == selectedIndex ? colors.onPrimary : colors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
```
- [ ] **Step 4: Run** PASS; analyze 0; grep clean.
- [ ] **Step 5: Commit** `git commit -m "feat: add FilterChipRow"`

---

## Task 12: ActiveFilterBanner

**Files:** Create `lib/widgets/inputs/active_filter_banner.dart`; Test `test/widgets/inputs/active_filter_banner_test.dart`

**Interfaces — Produces:** `ActiveFilterBanner({required String label, required VoidCallback onClear, IconData icon = Icons.label_outline, Color? color})` (color defaults to `context.colors.primary`).

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/active_filter_banner.dart';

void main() {
  testWidgets('shows the label and clears on tap of the close control', (tester) async {
    var cleared = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: ActiveFilterBanner(label: '#groceries', onClear: () => cleared = true)),
    ));
    expect(find.text('#groceries'), findsOneWidget);
    final hit = tester.getSize(find.ancestor(of: find.byIcon(Icons.close), matching: find.byType(GestureDetector)).first);
    expect(hit.width, greaterThanOrEqualTo(48));
    expect(hit.height, greaterThanOrEqualTo(48));
    await tester.tap(find.byIcon(Icons.close));
    expect(cleared, isTrue);
  });
}
```
- [ ] **Step 2: Run** — FAILS.
- [ ] **Step 3: Implement:**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class ActiveFilterBanner extends StatelessWidget {
  const ActiveFilterBanner({
    super.key,
    required this.label,
    required this.onClear,
    this.icon = Icons.label_outline,
    this.color,
  });

  final String label;
  final VoidCallback onClear;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? context.colors.primary;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.only(left: AppSpacing.md),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: tint.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: tint),
            const SizedBox(width: AppSpacing.xs),
            Text(label, style: AppTypography.labelMedium.copyWith(color: tint)),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClear,
              child: SizedBox(
                width: 48,
                height: 48,
                child: Center(child: Icon(Icons.close, size: 16, color: tint)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```
- [ ] **Step 4: Run** PASS; analyze 0; grep clean.
- [ ] **Step 5: Commit** `git commit -m "feat: add ActiveFilterBanner"`

---

## Task 13: AmountInput

**Files:** Create `lib/widgets/inputs/amount_input.dart`; Test `test/widgets/inputs/amount_input_test.dart`

**Interfaces — Produces:** `AmountInput({required TextEditingController controller, required String currencySymbol, MoneyType type = MoneyType.expense, bool autofocus = false, ValueChanged<String>? onChanged})`. Accepts only digits and `.`; no decimal-place limit (matches the old screens, which used `double.tryParse`).

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';

void main() {
  testWidgets('accepts digits and dot only and tints by type', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: AmountInput(controller: controller, currencySymbol: 'Rs', type: MoneyType.income)),
    ));
    await tester.enterText(find.byType(TextField), '12a.5b');
    expect(controller.text, '12.5');
    final style = tester.widget<TextField>(find.byType(TextField)).style!;
    expect(style.color, AppColors.light().income);
  });
}
```
- [ ] **Step 2: Run** — FAILS.
- [ ] **Step 3: Implement:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../money/money_text.dart';

class AmountInput extends StatelessWidget {
  const AmountInput({
    super.key,
    required this.controller,
    required this.currencySymbol,
    this.type = MoneyType.expense,
    this.autofocus = false,
    this.onChanged,
  });

  final TextEditingController controller;
  final String currencySymbol;
  final MoneyType type;
  final bool autofocus;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tint = type == MoneyType.income ? colors.income : colors.expense;
    final style = AppTypography.headlineMoney.copyWith(color: tint);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        onChanged: onChanged,
        textAlign: TextAlign.center,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
        style: style,
        decoration: InputDecoration(
          prefixText: '$currencySymbol ',
          prefixStyle: style,
          hintText: '0.00',
          hintStyle: style.copyWith(color: colors.textDisabled),
          border: InputBorder.none,
        ),
      ),
    );
  }
}
```
- [ ] **Step 4: Run** PASS; analyze 0; grep clean.
- [ ] **Step 5: Commit** `git commit -m "feat: add AmountInput"`

---

## Task 14: DateField

**Files:** Create `lib/widgets/inputs/date_field.dart`; Test `test/widgets/inputs/date_field_test.dart`

**Interfaces — Produces:** `DateField({required DateTime value, required ValueChanged<DateTime> onChanged, required DateTime firstDate, required DateTime lastDate, String label = 'Date'})`. Tapping the field opens `showDatePicker`; the Today/Yesterday chips appear only when that day is within `[firstDate, lastDate]`. Today reports `DateTime.now()` (keeps the time, as the old screens' default did); Yesterday reports `DateTime.now().subtract(1 day)`.

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/date_field.dart';

void main() {
  testWidgets('Yesterday and Today chips report dates; hidden when out of range', (tester) async {
    DateTime? picked;
    final now = DateTime.now();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: DateField(
          value: DateTime(2026, 1, 5),
          onChanged: (d) => picked = d,
          firstDate: DateTime(2020),
          lastDate: now,
        ),
      ),
    ));
    expect(find.text('Jan 5, 2026'), findsOneWidget);
    await tester.tap(find.text('Yesterday'));
    final y = now.subtract(const Duration(days: 1));
    expect(picked!.year, y.year);
    expect(picked!.month, y.month);
    expect(picked!.day, y.day);
    await tester.tap(find.text('Today'));
    expect(picked!.day, now.day);
  });

  testWidgets('chips hidden when today is after lastDate', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: DateField(
          value: DateTime(2026, 1, 5),
          onChanged: (_) {},
          firstDate: DateTime(2020),
          lastDate: DateTime(2021),
        ),
      ),
    ));
    expect(find.text('Today'), findsNothing);
    expect(find.text('Yesterday'), findsNothing);
  });
}
```
- [ ] **Step 2: Run** — FAILS.
- [ ] **Step 3: Implement:**

```dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.label = 'Date',
  });

  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final String label;

  bool _inRange(DateTime d) {
    final day = DateUtils.dateOnly(d);
    return !day.isBefore(DateUtils.dateOnly(firstDate)) && !day.isAfter(DateUtils.dateOnly(lastDate));
  }

  Future<void> _pick(BuildContext context) async {
    final initial = value.isAfter(lastDate) ? lastDate : value;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null) onChanged(picked);
  }

  Widget _chip(BuildContext context, String text, DateTime day) {
    final colors = context.colors;
    final active = DateUtils.isSameDay(value, day);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(day),
      child: SizedBox(
        height: 48,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              color: active ? colors.primaryContainer : colors.surface,
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(color: active ? colors.primary : colors.border),
            ),
            child: Text(
              text,
              style: AppTypography.labelMedium.copyWith(color: active ? colors.primary : colors.textSecondary),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: () => _pick(context),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            decoration: BoxDecoration(
              color: colors.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today_outlined, color: colors.textSecondary, size: 20),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    DateFormat('MMM d, yyyy').format(value),
                    style: AppTypography.bodyLarge.copyWith(color: colors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ),
        Row(
          children: [
            if (_inRange(yesterday)) _chip(context, 'Yesterday', yesterday),
            if (_inRange(yesterday) && _inRange(now)) const SizedBox(width: AppSpacing.sm),
            if (_inRange(now)) _chip(context, 'Today', now),
          ],
        ),
      ],
    );
  }
}
```
- [ ] **Step 4: Run** PASS; analyze 0; grep clean.
- [ ] **Step 5: Commit** `git commit -m "feat: add DateField"`

---

## Task 15: Restyle TagInputField in place

**Files:** Modify `lib/widgets/tag_input_field.dart` (same public API: `TagInputField({required List<String> tags, required ValueChanged<List<String>> onChanged})`); Test `test/widgets/tag_input_field_test.dart`

Behavior kept: tags are trimmed and lowercased, duplicates ignored. New: a trailing comma also adds the tag; tapping a chip removes it (whole chip is the 48dp hit area).

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/tag_input_field.dart';

class _Host extends StatefulWidget {
  const _Host();
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  List<String> tags = [];
  @override
  Widget build(BuildContext context) => TagInputField(tags: tags, onChanged: (t) => setState(() => tags = t));
}

void main() {
  Future<void> pump(WidgetTester tester) => tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: _Host()),
      ));

  testWidgets('submit adds a lowercase tag, duplicates are ignored', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'Food');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('#food'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'food');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('#food'), findsOneWidget);
  });

  testWidgets('trailing comma adds a tag and tapping a chip removes it', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'rent,');
    await tester.pump();
    expect(find.text('#rent'), findsOneWidget);
    await tester.tap(find.text('#rent'));
    await tester.pump();
    expect(find.text('#rent'), findsNothing);
  });
}
```
- [ ] **Step 2: Run** — FAILS (old widget shows `food` without `#`, no comma handling).
- [ ] **Step 3: Replace the file:**

```dart
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class TagInputField extends StatefulWidget {
  final List<String> tags;
  final ValueChanged<List<String>> onChanged;

  const TagInputField({super.key, required this.tags, required this.onChanged});

  @override
  State<TagInputField> createState() => _TagInputFieldState();
}

class _TagInputFieldState extends State<TagInputField> {
  final _ctrl = TextEditingController();

  void _add(String raw) {
    final tag = raw.replaceAll(',', '').trim().toLowerCase();
    _ctrl.clear();
    if (tag.isEmpty || widget.tags.contains(tag)) return;
    widget.onChanged([...widget.tags, tag]);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                textInputAction: TextInputAction.done,
                style: AppTypography.bodyLarge.copyWith(color: colors.textPrimary),
                onChanged: (v) {
                  if (v.endsWith(',')) _add(v);
                },
                onSubmitted: _add,
                decoration: InputDecoration(
                  hintText: 'Add tag (e.g. groceries)',
                  hintStyle: AppTypography.bodyLarge.copyWith(color: colors.textDisabled),
                  filled: true,
                  fillColor: colors.surfaceVariant,
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Add tag',
              icon: Icon(Icons.add_circle_rounded, color: colors.primary),
              onPressed: () => _add(_ctrl.text),
            ),
          ],
        ),
        if (widget.tags.isNotEmpty)
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final tag in widget.tags)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onChanged(widget.tags.where((t) => t != tag).toList()),
                  child: SizedBox(
                    height: 48,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('#$tag', style: AppTypography.labelMedium.copyWith(color: colors.primary)),
                            const SizedBox(width: AppSpacing.xs),
                            Icon(Icons.close, size: 14, color: colors.primary),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
```
- [ ] **Step 4: Run** PASS; analyze 0; grep hex/fontSize clean. The two current callers (`add_expense.dart`, `add_income.dart`) keep compiling (same API).
- [ ] **Step 5: Commit** `git commit -m "feat: restyle TagInputField with tokens and comma/chip-tap handling"`

---

## Task 16: CategorySelector and CategoryOption

**Files:** Create `lib/widgets/inputs/category_selector.dart`; Test `test/widgets/inputs/category_selector_test.dart`

**Interfaces — Produces:**
```dart
class CategoryOption {
  const CategoryOption({required String name, required String iconKey, required int colorValue, String? id});
  final String name, iconKey; final int colorValue; final String? id;
  bool get isCustom;            // id != null
  IconData get icon;            // getCategoryIcon(iconKey)
  Color get color;              // Color(colorValue)
  factory CategoryOption.fromMap(Map<String, dynamic> m); // keys: name, icon, color, id
}
CategorySelector({required List<CategoryOption> options, required String? selected,
  required ValueChanged<String> onSelected, required VoidCallback onAddNew,
  ValueChanged<CategoryOption>? onLongPressCustom})
```

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/category_selector.dart';

void main() {
  const food = CategoryOption(name: 'Food', iconKey: 'restaurant', colorValue: 0xFFFF9800);
  const gym = CategoryOption(name: 'Gym', iconKey: 'fitness_center', colorValue: 0xFF4CAF50, id: 'c1');

  testWidgets('tap selects, + New adds, long-press only fires for custom', (tester) async {
    String? selected;
    var added = false;
    CategoryOption? longPressed;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: CategorySelector(
          options: const [food, gym],
          selected: 'Food',
          onSelected: (n) => selected = n,
          onAddNew: () => added = true,
          onLongPressCustom: (o) => longPressed = o,
        ),
      ),
    ));
    await tester.tap(find.text('Gym'));
    expect(selected, 'Gym');
    await tester.tap(find.text('New'));
    expect(added, isTrue);
    await tester.longPress(find.text('Food'));
    expect(longPressed, isNull);
    await tester.longPress(find.text('Gym'));
    expect(longPressed?.id, 'c1');
  });

  test('fromMap reads stored category maps', () {
    final o = CategoryOption.fromMap({'name': 'Gym', 'icon': 'fitness_center', 'color': 0xFF4CAF50, 'id': 'c1'});
    expect(o.isCustom, isTrue);
    expect(o.name, 'Gym');
  });
}
```
- [ ] **Step 2: Run** — FAILS.
- [ ] **Step 3: Implement:**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';

class CategoryOption {
  const CategoryOption({
    required this.name,
    required this.iconKey,
    required this.colorValue,
    this.id,
  });

  final String name;
  final String iconKey;
  final int colorValue;
  final String? id;

  bool get isCustom => id != null;
  IconData get icon => getCategoryIcon(iconKey);
  Color get color => Color(colorValue);

  factory CategoryOption.fromMap(Map<String, dynamic> m) => CategoryOption(
        name: m['name'] as String,
        iconKey: m['icon'] as String,
        colorValue: m['color'] as int,
        id: m['id'] as String?,
      );
}

class CategorySelector extends StatelessWidget {
  const CategorySelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.onAddNew,
    this.onLongPressCustom,
  });

  final List<CategoryOption> options;
  final String? selected;
  final ValueChanged<String> onSelected;
  final VoidCallback onAddNew;
  final ValueChanged<CategoryOption>? onLongPressCustom;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final o in options)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelected(o.name),
                onLongPress: o.isCustom && onLongPressCustom != null ? () => onLongPressCustom!(o) : null,
                child: SizedBox(
                  height: 48,
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: o.name == selected ? o.color.withValues(alpha: 0.16) : colors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(color: o.name == selected ? o.color : colors.border, width: 1.5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(o.icon, size: 18, color: o.color),
                          const SizedBox(width: AppSpacing.sm),
                          Text(o.name, style: AppTypography.labelMedium.copyWith(color: colors.textPrimary)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAddNew,
            child: SizedBox(
              height: 48,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(color: colors.primary.withValues(alpha: 0.4), width: 1.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 18, color: colors.primary),
                      const SizedBox(width: AppSpacing.xs),
                      Text('New', style: AppTypography.labelMedium.copyWith(color: colors.primary)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
```
- [ ] **Step 4: Run** PASS; analyze 0; grep clean.
- [ ] **Step 5: Commit** `git commit -m "feat: add CategorySelector and CategoryOption"`

---

## Task 17: CategoryEditorSheet

**Files:** Create `lib/widgets/inputs/category_editor_sheet.dart`; Test `test/widgets/inputs/category_editor_sheet_test.dart`

Replaces the old add-category and edit-category dialogs. Swatches use `kColorPool` (colors are stored user data, so the palette stays), icons use the existing `CategoryIconPickerGrid` (`lib/widgets/category_icon_picker_grid.dart`, args `selectedIcon`, `selectedColor`, `primary`, `onIconSelected`).

**Interfaces — Produces:**
```dart
class CategoryEditorResult { const CategoryEditorResult({required String name, required String iconKey, required int colorValue}); }
Future<CategoryEditorResult?> showCategoryEditorSheet(BuildContext context, {
  String title = 'New Category', String submitLabel = 'Add Category',
  String initialName = '', String initialIconKey = 'restaurant', int? initialColorValue})
```
Returns null when dismissed. Name is trimmed; the submit button is disabled while the name is empty.

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/constants.dart';
import 'package:expense_tracker/widgets/inputs/category_editor_sheet.dart';

void main() {
  Future<void> openSheet(WidgetTester tester, void Function(CategoryEditorResult?) onDone,
      {String initialName = ''}) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => onDone(await showCategoryEditorSheet(context, initialName: initialName)),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('submit is disabled until a name is entered, then returns the result', (tester) async {
    CategoryEditorResult? result;
    await openSheet(tester, (r) => result = r);
    expect(find.text('New Category'), findsOneWidget);
    await tester.tap(find.text('Add Category'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('New Category'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  Pets  ');
    await tester.pump();
    await tester.tap(find.text('Add Category'));
    await tester.pumpAndSettle();
    expect(result!.name, 'Pets');
    expect(result!.colorValue, kColorPool.first);
    expect(result!.iconKey, 'restaurant');
  });
}
```
- [ ] **Step 2: Run** — FAILS.
- [ ] **Step 3: Implement:**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../category_icon_picker_grid.dart';
import '../feedback/app_button.dart';
import '../layout/app_bottom_sheet.dart';
import '../money/category_icon.dart';
import 'app_text_field.dart';

class CategoryEditorResult {
  const CategoryEditorResult({required this.name, required this.iconKey, required this.colorValue});
  final String name;
  final String iconKey;
  final int colorValue;
}

Future<CategoryEditorResult?> showCategoryEditorSheet(
  BuildContext context, {
  String title = 'New Category',
  String submitLabel = 'Add Category',
  String initialName = '',
  String initialIconKey = 'restaurant',
  int? initialColorValue,
}) {
  return showAppBottomSheet<CategoryEditorResult>(
    context,
    title: title,
    child: _CategoryEditorBody(
      submitLabel: submitLabel,
      initialName: initialName,
      initialIconKey: initialIconKey,
      initialColorValue: initialColorValue ?? kColorPool.first,
    ),
  );
}

class _CategoryEditorBody extends StatefulWidget {
  const _CategoryEditorBody({
    required this.submitLabel,
    required this.initialName,
    required this.initialIconKey,
    required this.initialColorValue,
  });

  final String submitLabel;
  final String initialName;
  final String initialIconKey;
  final int initialColorValue;

  @override
  State<_CategoryEditorBody> createState() => _CategoryEditorBodyState();
}

class _CategoryEditorBodyState extends State<_CategoryEditorBody> {
  late final TextEditingController _name = TextEditingController(text: widget.initialName);
  late String _iconKey = widget.initialIconKey;
  late int _colorValue = widget.initialColorValue;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final name = _name.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CategoryIcon(icon: getCategoryIcon(_iconKey), color: Color(_colorValue), size: 56),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Text(
                name.isEmpty ? 'Preview' : name,
                style: AppTypography.titleMedium.copyWith(
                  color: name.isEmpty ? colors.textDisabled : colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(label: 'Name', controller: _name, hint: 'Category name', autofocus: true),
        const SizedBox(height: AppSpacing.lg),
        Text('Color', style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          children: [
            for (final c in kColorPool)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _colorValue = c),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: c == _colorValue ? Border.all(color: colors.textPrimary, width: 2.5) : null,
                      ),
                      child: c == _colorValue ? Icon(Icons.check, color: colors.surface, size: 16) : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Icon', style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
        const SizedBox(height: AppSpacing.sm),
        CategoryIconPickerGrid(
          selectedIcon: _iconKey,
          selectedColor: _colorValue,
          primary: colors.primary,
          onIconSelected: (key) => setState(() => _iconKey = key),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
          label: widget.submitLabel,
          onPressed: name.isEmpty
              ? null
              : () => Navigator.of(context).pop(
                    CategoryEditorResult(name: name, iconKey: _iconKey, colorValue: _colorValue),
                  ),
        ),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }
}
```
- [ ] **Step 4: Run** PASS. If the icon grid overflows in the 800x600 test surface, wrap the test in `tester.view.physicalSize = const Size(800, 1600); addTearDown(tester.view.reset);` — do not change the widget for a test-only reason. `flutter analyze lib/widgets/inputs/category_editor_sheet.dart` 0; grep hex/fontSize clean.
- [ ] **Step 5: Commit** `git commit -m "feat: add CategoryEditorSheet"`

---

## Task 18: TransactionForm

**Files:** Create `lib/widgets/transactions/transaction_form.dart`; Test `test/widgets/transactions/transaction_form_test.dart`

Callback-driven form used by Add Expense, Add Income and Edit Transaction. No provider access, so it is testable without Firebase. It replaces the duplicated ~900-line screen bodies.

**Interfaces — Consumes:** `AmountInput`, `AppTextField`, `CategorySelector`/`CategoryOption`, `showCategoryEditorSheet`/`CategoryEditorResult`, `DateField`, `SegmentedToggle`/`SegmentOption`, `TagInputField` (`lib/widgets/tag_input_field.dart`), `AppButton`, `showConfirmDialog`, `showAppBottomSheet`, `showTopToast` (`lib/utils/top_toast.dart`), `MoneyType`, `TransactionModel`.

**Interfaces — Produces:**
```dart
class TransactionFormResult {
  const TransactionFormResult({required this.title, required this.amount, required this.type,
    required this.category, required this.date, required this.notes, required this.tags});
  final String title; final double amount; final String type; // 'expense' | 'income'
  final String category; final DateTime date; final String notes; final List<String> tags;
}

class TransactionForm extends StatefulWidget {
  const TransactionForm({
    super.key,
    required this.initialType,
    required this.submitLabel,
    required this.currencySymbol,
    required this.categoriesFor,     // List<CategoryOption> Function(String type)
    required this.onCreateCategory,  // Future<bool> Function(String type, CategoryEditorResult r)
    required this.onUpdateCategory,  // Future<bool> Function(String type, CategoryOption o, CategoryEditorResult r)
    required this.onDeleteCategory,  // Future<bool> Function(String type, CategoryOption o)
    required this.onSubmit,          // Future<bool> Function(TransactionFormResult r)
    this.allowTypeSwitch = false,
    this.initial,                    // TransactionModel? (edit mode)
    this.lastDate,                   // default: DateTime.now()
  });
}
```

Behavior (all preserved from the old screens unless marked NEW):
- Amount, title, category, date, tags, notes ("+ Add note" reveals the field; shown open if the initial notes are non-empty).
- Validation on submit, shown as toasts: empty title -> `Please enter a title`; `double.tryParse(amount.trim())` null or `<= 0` -> `Please enter a valid amount` (both `isError: true`). The button is always enabled; it shows a spinner while saving.
- Title hint: expense `e.g. Grocery Shopping`, income `e.g. Monthly Salary`.
- Default category = first option for the type; in edit mode the initial category if it exists in the options, otherwise the first. If the selected category disappears from the options (e.g. deleted), fall back to the first.
- `allowTypeSwitch`: shows an Expense/Income `SegmentedToggle`; switching resets the category to the first option of the new type.
- Category chips: tap selects; NEW long-press on a custom chip opens a sheet with Edit / Delete. Add: `showCategoryEditorSheet` then `onCreateCategory`; on success select the new name. Edit (`Edit Category` / `Save Category`): `onUpdateCategory`; on success `Category updated` toast and follow a rename if the edited one was selected; on failure `Failed to update category` error toast. Delete: `showConfirmDialog(title: 'Delete Category', message: 'Delete "<name>" and all expenses/income related to this category?', confirmLabel: 'Delete', destructive: true)`; on confirm `onDeleteCategory`; on success `"<name>" category deleted` toast and reselect the first option if the deleted one was selected.
- NEW: unsaved-changes guard. `PopScope(canPop: !dirty)`; a blocked back shows `showConfirmDialog(title: 'Discard changes?', message: 'You have unsaved changes that will be lost.', confirmLabel: 'Discard', destructive: true)` and pops on confirm. Dirty = a snapshot of title|amount|notes|type|category|date-day|tags differs from the snapshot taken in `initState`. Direct `Navigator.pop` (used by the wrappers after a save) is not blocked.
- Amount autofocus only when `initial == null`.

- [ ] **Step 1: Failing test** `test/widgets/transactions/transaction_form_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/category_selector.dart';
import 'package:expense_tracker/widgets/transactions/transaction_form.dart';

const _food = CategoryOption(name: 'Food', iconKey: 'restaurant', colorValue: 0xFFFF9800);
const _bills = CategoryOption(name: 'Bills', iconKey: 'receipt_long', colorValue: 0xFF4CAF50);
const _salary = CategoryOption(name: 'Salary', iconKey: 'payments', colorValue: 0xFF4CAF50);

List<CategoryOption> _cats(String type) => type == 'expense' ? [_food, _bills] : [_salary];

Widget _host({
  required Future<bool> Function(TransactionFormResult) onSubmit,
  String type = 'expense',
  bool allowTypeSwitch = false,
  TransactionModel? initial,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: TransactionForm(
        initialType: type,
        submitLabel: 'Save Expense',
        currencySymbol: '\$',
        allowTypeSwitch: allowTypeSwitch,
        initial: initial,
        categoriesFor: _cats,
        onCreateCategory: (t, r) async => true,
        onUpdateCategory: (t, o, r) async => true,
        onDeleteCategory: (t, o) async => true,
        onSubmit: onSubmit,
      ),
    ),
  );
}

Future<void> _flushToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('empty title and invalid amount show the original toast texts', (tester) async {
    var submitted = false;
    await tester.pumpWidget(_host(onSubmit: (r) async => submitted = true));
    await tester.tap(find.text('Save Expense'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Please enter a title'), findsOneWidget);
    await _flushToast(tester);

    await tester.enterText(find.widgetWithText(TextField, 'e.g. Grocery Shopping'), 'Lunch');
    await tester.tap(find.text('Save Expense'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Please enter a valid amount'), findsOneWidget);
    expect(submitted, isFalse);
    await _flushToast(tester);
  });

  testWidgets('valid submit passes trimmed fields and the default category', (tester) async {
    TransactionFormResult? got;
    await tester.pumpWidget(_host(onSubmit: (r) async {
      got = r;
      return true;
    }));
    await tester.enterText(find.widgetWithText(TextField, 'e.g. Grocery Shopping'), '  Lunch ');
    await tester.enterText(find.widgetWithText(TextField, '0.00'), '12.5');
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(got!.title, 'Lunch');
    expect(got!.amount, 12.5);
    expect(got!.type, 'expense');
    expect(got!.category, 'Food');
    expect(got!.tags, isEmpty);
  });

  testWidgets('type switch resets category and changes the title hint', (tester) async {
    TransactionFormResult? got;
    await tester.pumpWidget(_host(allowTypeSwitch: true, onSubmit: (r) async {
      got = r;
      return true;
    }));
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    expect(find.text('e.g. Monthly Salary'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'e.g. Monthly Salary'), 'Pay');
    await tester.enterText(find.widgetWithText(TextField, '0.00'), '100');
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(got!.type, 'income');
    expect(got!.category, 'Salary');
  });

  testWidgets('edit mode prefills fields', (tester) async {
    final tx = TransactionModel(
      id: '1', userId: 'u', title: 'Rent', amount: 500, type: 'expense',
      category: 'Bills', date: DateTime(2026, 3, 1), notes: 'March', tags: const ['home'],
    );
    await tester.pumpWidget(_host(initial: tx, onSubmit: (r) async => true));
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('500.00'), findsOneWidget);
    expect(find.text('March'), findsOneWidget);
    expect(find.text('#home'), findsOneWidget);
  });

  testWidgets('back with unsaved changes asks to discard', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(),
                body: TransactionForm(
                  initialType: 'expense',
                  submitLabel: 'Save Expense',
                  currencySymbol: '\$',
                  categoriesFor: _cats,
                  onCreateCategory: (t, r) async => true,
                  onUpdateCategory: (t, o, r) async => true,
                  onDeleteCategory: (t, o) async => true,
                  onSubmit: (r) async => true,
                ),
              ),
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'e.g. Grocery Shopping'), 'Lunch');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Save Expense'), findsNothing);
  });

  testWidgets('deleting a custom category confirms, calls back and toasts', (tester) async {
    const custom = CategoryOption(name: 'Gym', iconKey: 'fitness_center', colorValue: 0xFF4CAF50, id: 'c1');
    CategoryOption? deleted;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TransactionForm(
          initialType: 'expense',
          submitLabel: 'Save Expense',
          currencySymbol: '\$',
          categoriesFor: (t) => const [_food, custom],
          onCreateCategory: (t, r) async => true,
          onUpdateCategory: (t, o, r) async => true,
          onDeleteCategory: (t, o) async {
            deleted = o;
            return true;
          },
          onSubmit: (r) async => true,
        ),
      ),
    ));
    await tester.longPress(find.text('Gym'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Category'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(deleted?.id, 'c1');
    expect(find.text('"Gym" category deleted'), findsOneWidget);
    await _flushToast(tester);
  });
}
```
- [ ] **Step 2: Run** `flutter test test/widgets/transactions/transaction_form_test.dart` — FAILS (file missing).
- [ ] **Step 3: Implement `lib/widgets/transactions/transaction_form.dart`:**

```dart
import 'package:flutter/material.dart';
import '../../models/transaction_model.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/top_toast.dart';
import '../feedback/app_button.dart';
import '../feedback/confirm_dialog.dart';
import '../inputs/amount_input.dart';
import '../inputs/app_text_field.dart';
import '../inputs/category_editor_sheet.dart';
import '../inputs/category_selector.dart';
import '../inputs/date_field.dart';
import '../inputs/segmented_toggle.dart';
import '../layout/app_bottom_sheet.dart';
import '../money/money_text.dart';
import '../tag_input_field.dart';

class TransactionFormResult {
  const TransactionFormResult({
    required this.title,
    required this.amount,
    required this.type,
    required this.category,
    required this.date,
    required this.notes,
    required this.tags,
  });

  final String title;
  final double amount;
  final String type;
  final String category;
  final DateTime date;
  final String notes;
  final List<String> tags;
}

class TransactionForm extends StatefulWidget {
  const TransactionForm({
    super.key,
    required this.initialType,
    required this.submitLabel,
    required this.currencySymbol,
    required this.categoriesFor,
    required this.onCreateCategory,
    required this.onUpdateCategory,
    required this.onDeleteCategory,
    required this.onSubmit,
    this.allowTypeSwitch = false,
    this.initial,
    this.lastDate,
  });

  final String initialType;
  final String submitLabel;
  final String currencySymbol;
  final List<CategoryOption> Function(String type) categoriesFor;
  final Future<bool> Function(String type, CategoryEditorResult result) onCreateCategory;
  final Future<bool> Function(String type, CategoryOption option, CategoryEditorResult result) onUpdateCategory;
  final Future<bool> Function(String type, CategoryOption option) onDeleteCategory;
  final Future<bool> Function(TransactionFormResult result) onSubmit;
  final bool allowTypeSwitch;
  final TransactionModel? initial;
  final DateTime? lastDate;

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  late String _type;
  late String _category;
  late DateTime _date;
  late List<String> _tags;
  late final String _snapshot;
  bool _saving = false;
  bool _notesOpen = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _title = TextEditingController(text: initial?.title ?? '');
    _amount = TextEditingController(text: initial == null ? '' : initial.amount.toStringAsFixed(2));
    _notes = TextEditingController(text: initial?.notes ?? '');
    _type = widget.initialType;
    _date = initial?.date ?? DateTime.now();
    _tags = List.of(initial?.tags ?? const <String>[]);
    final options = widget.categoriesFor(_type);
    final wanted = initial?.category;
    _category = wanted != null && options.any((o) => o.name == wanted)
        ? wanted
        : (options.isNotEmpty ? options.first.name : '');
    _notesOpen = _notes.text.isNotEmpty;
    _snapshot = _snap();
    for (final c in [_title, _amount, _notes]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _snap() =>
      '${_title.text}|${_amount.text}|${_notes.text}|$_type|$_category|${_date.year}-${_date.month}-${_date.day}|${_tags.join(',')}';

  bool get _dirty => _snap() != _snapshot;

  String _firstCategory(String type) {
    final options = widget.categoriesFor(type);
    return options.isNotEmpty ? options.first.name : '';
  }

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty) {
      showTopToast(context, 'Please enter a title', isError: true);
      return;
    }
    final amount = double.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) {
      showTopToast(context, 'Please enter a valid amount', isError: true);
      return;
    }
    setState(() => _saving = true);
    await widget.onSubmit(TransactionFormResult(
      title: _title.text.trim(),
      amount: amount,
      type: _type,
      category: _category,
      date: _date,
      notes: _notes.text.trim(),
      tags: List.of(_tags),
    ));
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _addCategory() async {
    final result = await showCategoryEditorSheet(context);
    if (result == null) return;
    final ok = await widget.onCreateCategory(_type, result);
    if (!mounted || !ok) return;
    setState(() => _category = result.name);
  }

  Future<void> _customCategoryActions(CategoryOption option) async {
    final action = await showAppBottomSheet<String>(
      context,
      title: option.name,
      child: Builder(
        builder: (ctx) => Column(
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit'),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: ctx.colors.danger),
              title: Text('Delete', style: TextStyle(color: ctx.colors.danger)),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'edit') await _editCategory(option);
    if (action == 'delete') await _deleteCategory(option);
  }

  Future<void> _editCategory(CategoryOption option) async {
    final result = await showCategoryEditorSheet(
      context,
      title: 'Edit Category',
      submitLabel: 'Save Category',
      initialName: option.name,
      initialIconKey: option.iconKey,
      initialColorValue: option.colorValue,
    );
    if (result == null || !mounted) return;
    final ok = await widget.onUpdateCategory(_type, option, result);
    if (!mounted) return;
    if (!ok) {
      showTopToast(context, 'Failed to update category', isError: true);
      return;
    }
    setState(() {
      if (_category == option.name) _category = result.name;
    });
    showTopToast(context, 'Category updated');
  }

  Future<void> _deleteCategory(CategoryOption option) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Category',
      message: 'Delete "${option.name}" and all expenses/income related to this category?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final ok = await widget.onDeleteCategory(_type, option);
    if (!mounted || !ok) return;
    setState(() {
      if (_category == option.name) _category = _firstCategory(_type);
    });
    showTopToast(context, '"${option.name}" category deleted');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final options = widget.categoriesFor(_type);
    if (options.isNotEmpty && !options.any((o) => o.name == _category)) {
      _category = options.first.name;
    }
    final isIncome = _type == 'income';
    final lastDate = widget.lastDate ?? DateTime.now();

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text(text, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
        );

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await showConfirmDialog(
          context,
          title: 'Discard changes?',
          message: 'You have unsaved changes that will be lost.',
          confirmLabel: 'Discard',
          destructive: true,
        );
        if (discard && context.mounted) Navigator.of(context).pop();
      },
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.xxl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.allowTypeSwitch) ...[
                    SegmentedToggle<String>(
                      options: const [SegmentOption('expense', 'Expense'), SegmentOption('income', 'Income')],
                      value: _type,
                      onChanged: (v) => setState(() {
                        _type = v;
                        _category = _firstCategory(v);
                      }),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  AmountInput(
                    controller: _amount,
                    currencySymbol: widget.currencySymbol,
                    type: isIncome ? MoneyType.income : MoneyType.expense,
                    autofocus: widget.initial == null,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    label: 'Title',
                    controller: _title,
                    hint: isIncome ? 'e.g. Monthly Salary' : 'e.g. Grocery Shopping',
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  label('Category'),
                  CategorySelector(
                    options: options,
                    selected: _category,
                    onSelected: (n) => setState(() => _category = n),
                    onAddNew: _addCategory,
                    onLongPressCustom: _customCategoryActions,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  DateField(
                    value: _date,
                    onChanged: (d) => setState(() => _date = d),
                    firstDate: DateTime(2020),
                    lastDate: lastDate,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  label('Tags'),
                  TagInputField(tags: _tags, onChanged: (t) => setState(() => _tags = t)),
                  const SizedBox(height: AppSpacing.lg),
                  if (_notesOpen)
                    AppTextField(
                      label: 'Notes',
                      controller: _notes,
                      hint: 'Add additional details…',
                      maxLines: 4,
                    )
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _notesOpen = true),
                        child: const Text('+ Add note'),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
            child: AppButton(
              label: widget.submitLabel,
              loading: _saving,
              onPressed: _saving ? null : _submit,
            ),
          ),
        ],
      ),
    );
  }
}
```
- [ ] **Step 4: Run** `flutter test test/widgets/transactions/transaction_form_test.dart` — all PASS (real output). If a finder cannot find the field by hint text (Flutter shows the hint of an `AppTextField` as `hintText` inside the `TextField`), use `find.byType(TextField).at(n)` for that finder and note it; do not change the widget for the test.
- [ ] **Step 5:** `flutter analyze lib/widgets/transactions/transaction_form.dart` 0 issues. `grep -nE "Color\(0x|fontSize:|Colors\." lib/widgets/transactions/transaction_form.dart` prints nothing.
- [ ] **Step 6: Commit** `git commit -m "feat: add callback-driven TransactionForm"`

---

## Task 19: TransactionFormHost and Add Expense / Add Income screens

**Files:** Create `lib/widgets/transactions/transaction_form_host.dart`; Rewrite `lib/screens/add_expense.dart`, `lib/screens/add_income.dart`

No new unit test (the host talks to Firebase-backed providers); verification is analyze plus the checklist below. `lib/utils/keyboard_dialog_insets.dart` and `lib/widgets/category_icon_picker_grid.dart` stay (the picker grid is still used by `CategoryEditorSheet`; `keyboard_dialog_insets.dart` becomes unused by these screens, leave it for the other screens that may still import it — check with `grep -rn keyboard_dialog_insets lib` and only delete the file if nothing imports it).

**Interfaces — Produces:**
```dart
class TransactionFormHost extends StatefulWidget {
  const TransactionFormHost({
    super.key,
    required this.initialType,
    required this.submitLabel,
    required this.onSubmit,   // Future<bool> Function(BuildContext context, TransactionFormResult result)
    this.allowTypeSwitch = false,
    this.initial,
    this.lastDate,
  });
}
```

- [ ] **Step 1: Create `transaction_form_host.dart`:**

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/transaction_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/transaction_provider.dart';
import '../inputs/category_selector.dart';
import 'transaction_form.dart';

class TransactionFormHost extends StatefulWidget {
  const TransactionFormHost({
    super.key,
    required this.initialType,
    required this.submitLabel,
    required this.onSubmit,
    this.allowTypeSwitch = false,
    this.initial,
    this.lastDate,
  });

  final String initialType;
  final String submitLabel;
  final Future<bool> Function(BuildContext context, TransactionFormResult result) onSubmit;
  final bool allowTypeSwitch;
  final TransactionModel? initial;
  final DateTime? lastDate;

  @override
  State<TransactionFormHost> createState() => _TransactionFormHostState();
}

class _TransactionFormHostState extends State<TransactionFormHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      if (auth.userId.isNotEmpty) {
        Provider.of<CategoryProvider>(context, listen: false).fetchCustomCategories(auth.userId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final cats = Provider.of<CategoryProvider>(context);
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);

    return TransactionForm(
      initialType: widget.initialType,
      submitLabel: widget.submitLabel,
      currencySymbol: auth.currencySymbol,
      allowTypeSwitch: widget.allowTypeSwitch,
      initial: widget.initial,
      lastDate: widget.lastDate,
      categoriesFor: (type) => (type == 'expense' ? cats.allExpenseCategories : cats.allIncomeCategories)
          .map(CategoryOption.fromMap)
          .toList(),
      onCreateCategory: (type, r) => cats.addCustomCategory(
        userId: auth.userId,
        name: r.name,
        icon: r.iconKey,
        color: r.colorValue,
        type: type,
      ),
      onUpdateCategory: (type, option, r) async {
        final ok = await cats.updateCustomCategory(
          userId: auth.userId,
          categoryId: option.id!,
          name: r.name,
          icon: r.iconKey,
          color: r.colorValue,
          type: type,
        );
        if (ok && option.name != r.name) {
          await txProvider.renameCategoryInTransactions(
            userId: auth.userId,
            oldCategory: option.name,
            newCategory: r.name,
            type: type,
          );
        }
        return ok;
      },
      onDeleteCategory: (type, option) async {
        await txProvider.deleteTransactionsByCategory(auth.userId, option.name);
        return cats.deleteCustomCategory(userId: auth.userId, categoryId: option.id!);
      },
      onSubmit: (result) => widget.onSubmit(context, result),
    );
  }
}
```

- [ ] **Step 2: Rewrite `lib/screens/add_expense.dart`** (delete the whole old body; the class name and `const AddExpenseScreen({super.key})` stay so `main.dart` routing is unchanged):

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../utils/top_toast.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/transactions/transaction_form.dart';
import '../widgets/transactions/transaction_form_host.dart';

class AddExpenseScreen extends StatelessWidget {
  const AddExpenseScreen({super.key});

  static Future<bool> _submit(BuildContext context, TransactionFormResult r) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    final ok = await txProvider.addExpense(
      userId: auth.userId,
      title: r.title,
      amount: r.amount,
      category: r.category,
      date: r.date,
      notes: r.notes,
      tags: r.tags,
    );
    if (!context.mounted) return ok;
    if (ok) {
      showTopToast(context, 'Expense added successfully');
      Navigator.pop(context);
    } else {
      showTopToast(context, txProvider.error ?? 'Failed to add expense', isError: true);
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    return const AppScaffold(
      topBar: AppTopBar.standard(title: 'Add Expense'),
      body: TransactionFormHost(
        initialType: 'expense',
        submitLabel: 'Save Expense',
        onSubmit: _submit,
      ),
    );
  }
}
```
- [ ] **Step 3: Rewrite `lib/screens/add_income.dart`** identically with: class `AddIncomeScreen`, title `Add Income`, `initialType: 'income'`, `submitLabel: 'Save Income'`, `txProvider.addIncome(...)`, toasts `Income added successfully` / `txProvider.error ?? 'Failed to add income'`.
- [ ] **Step 4: Verify.** `flutter analyze lib/screens/add_expense.dart lib/screens/add_income.dart lib/widgets/transactions` 0 issues. `grep -nE "Color\(0x|fontSize:" lib/screens/add_expense.dart lib/screens/add_income.dart lib/widgets/transactions/transaction_form_host.dart` prints nothing. `wc -l lib/screens/add_expense.dart lib/screens/add_income.dart` each under 60. `flutter test` — only the known `widget_test.dart` failure remains.
- [ ] **Step 5: Behavior checklist (report each as present/absent with file:line):** `fetchCustomCategories` on open; `addExpense`/`addIncome` argument list unchanged; success toast strings; failure toast falls back to `txProvider.error`; `Navigator.pop` after success; category add/delete calls (`addCustomCategory`, `deleteTransactionsByCategory`, `deleteCustomCategory`); route names `/add_expense` and `/add_income` still resolve in `lib/main.dart` (untouched).
- [ ] **Step 6: Commit** `git add lib/widgets/transactions/transaction_form_host.dart lib/screens/add_expense.dart lib/screens/add_income.dart && git commit -m "feat: redesign add expense/income on the shared TransactionForm"`

---

## Task 20: Edit Transaction screen

**Files:** Rewrite `lib/screens/edit_transaction.dart`

- [ ] **Step 1: Rewrite the file** (constructor `const EditTransactionScreen({super.key, required this.transaction})` unchanged; it is pushed with `MaterialPageRoute` from the lists):

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/transaction_provider.dart';
import '../utils/top_toast.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/transactions/transaction_form.dart';
import '../widgets/transactions/transaction_form_host.dart';

class EditTransactionScreen extends StatelessWidget {
  final TransactionModel transaction;

  const EditTransactionScreen({super.key, required this.transaction});

  Future<bool> _submit(BuildContext context, TransactionFormResult r) async {
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    final ok = await txProvider.updateTransaction(transaction.copyWith(
      title: r.title,
      amount: r.amount,
      type: r.type,
      category: r.category,
      date: r.date,
      notes: r.notes,
      tags: r.tags,
    ));
    if (!context.mounted) return ok;
    if (ok) {
      showTopToast(context, 'Transaction updated successfully');
      Navigator.pop(context);
    } else {
      showTopToast(context, txProvider.error ?? 'Failed to update transaction', isError: true);
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      topBar: const AppTopBar.standard(title: 'Edit Transaction'),
      body: TransactionFormHost(
        initialType: transaction.type,
        initial: transaction,
        allowTypeSwitch: true,
        submitLabel: 'Save Changes',
        lastDate: DateTime.now().add(const Duration(days: 3650)),
        onSubmit: _submit,
      ),
    );
  }
}
```
NEW vs old (documented superset): the edit form now also edits tags, and offers category edit/delete via long-press exactly like the add forms. Old behavior preserved: type switch resets the category, future dates allowed up to 10 years, `copyWith` keeps `id`/`userId`.

- [ ] **Step 2: Verify.** `flutter analyze lib/screens/edit_transaction.dart` 0; grep for hex/fontSize prints nothing; `wc -l` under 60; `grep -rn "EditTransactionScreen" lib` shows the same constructor call sites as before (`transactions_history.dart`, `income_list_screen.dart`, `expense_list_screen.dart`) and no analyzer errors from them.
- [ ] **Step 3: Behavior checklist:** `updateTransaction` receives a `copyWith` of the original; success toast `Transaction updated successfully`; failure toast `txProvider.error ?? 'Failed to update transaction'`; pop after success.
- [ ] **Step 4: Commit** `git commit -m "feat: redesign edit transaction on the shared TransactionForm"`

---

## Task 21: TransactionGroupedSliver

**Files:** Create `lib/widgets/transactions/transaction_grouped_sliver.dart`; Test `test/widgets/transactions/transaction_grouped_sliver_test.dart`

Date-grouped tile list used by History, Income List and Expense List.

**Interfaces — Consumes:** `DayGroup` (`lib/utils/transaction_grouping.dart`), `DateGroupHeader`, `TransactionTile`, `MoneyType`, `getCategoryColor`, `getCategoryIconByName` (`lib/utils/constants.dart`).

**Interfaces — Produces:**
```dart
TransactionGroupedSliver({
  required List<DayGroup> groups, required String currencySymbol,
  required List<Map<String, dynamic>> customCategories, required Set<String> selectedIds,
  required bool selectionMode, required bool useRelativeDayLabels,
  required ValueChanged<TransactionModel> onTap, required ValueChanged<TransactionModel> onLongPress,
  required ValueChanged<TransactionModel> onSwipeDelete, ValueChanged<String>? onTagTap})
```
Rows: a `DateGroupHeader` per day then a `TransactionTile` per transaction (subtitle `<category> · <h:mm a>`). When not in selection mode each tile is a `Dismissible` (end-to-start, `danger` background with a delete icon) calling `onSwipeDelete` (the caller deletes and toasts, as the old screens did).

- [ ] **Step 1: Failing test:**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/transaction_grouping.dart';
import 'package:expense_tracker/widgets/transactions/transaction_grouped_sliver.dart';

TransactionModel _tx(String id, String type, double amount, DateTime d, {List<String> tags = const []}) =>
    TransactionModel(id: id, userId: 'u', title: 'T-$id', amount: amount, type: type,
        category: 'Food', date: d, tags: tags);

Widget _host(List<TransactionModel> txs, {
  Set<String> selected = const {},
  bool selectionMode = false,
  ValueChanged<TransactionModel>? onTap,
  ValueChanged<TransactionModel>? onLongPress,
  ValueChanged<TransactionModel>? onSwipe,
  ValueChanged<String>? onTag,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: CustomScrollView(slivers: [
        TransactionGroupedSliver(
          groups: groupByDay(txs),
          currencySymbol: '\$',
          customCategories: const [],
          selectedIds: selected,
          selectionMode: selectionMode,
          useRelativeDayLabels: false,
          onTap: onTap ?? (_) {},
          onLongPress: onLongPress ?? (_) {},
          onSwipeDelete: onSwipe ?? (_) {},
          onTagTap: onTag,
        ),
      ]),
    ),
  );
}

void main() {
  final txs = [
    _tx('a', 'expense', 30, DateTime(2026, 3, 14, 18), tags: const ['work']),
    _tx('b', 'income', 100, DateTime(2026, 3, 13, 9)),
  ];

  testWidgets('renders a header per day and a tile per transaction', (tester) async {
    await tester.pumpWidget(_host(txs));
    expect(find.text('Sat, 14 Mar'), findsOneWidget);
    expect(find.text('Fri, 13 Mar'), findsOneWidget);
    expect(find.text('T-a'), findsOneWidget);
    expect(find.text('T-b'), findsOneWidget);
  });

  testWidgets('tap, long-press and tag tap are reported', (tester) async {
    TransactionModel? tapped, pressed;
    String? tag;
    await tester.pumpWidget(_host(txs, onTap: (t) => tapped = t, onLongPress: (t) => pressed = t, onTag: (t) => tag = t));
    await tester.tap(find.text('T-a'));
    expect(tapped?.id, 'a');
    await tester.longPress(find.text('T-b'));
    expect(pressed?.id, 'b');
    await tester.tap(find.text('#work'));
    expect(tag, 'work');
  });

  testWidgets('swipe deletes when not selecting, not while selecting', (tester) async {
    TransactionModel? swiped;
    await tester.pumpWidget(_host(txs, onSwipe: (t) => swiped = t));
    await tester.drag(find.text('T-a'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(swiped?.id, 'a');

    swiped = null;
    await tester.pumpWidget(_host(txs, selectionMode: true, selected: {'b'}, onSwipe: (t) => swiped = t));
    await tester.drag(find.text('T-b'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(swiped, isNull);
    expect(find.byType(Checkbox), findsNWidgets(2));
  });
}
```
- [ ] **Step 2: Run** — FAILS.
- [ ] **Step 3: Implement:**

```dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/transaction_model.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/constants.dart';
import '../../utils/transaction_grouping.dart';
import '../money/date_group_header.dart';
import '../money/money_text.dart';
import '../money/transaction_tile.dart';

class TransactionGroupedSliver extends StatelessWidget {
  const TransactionGroupedSliver({
    super.key,
    required this.groups,
    required this.currencySymbol,
    required this.customCategories,
    required this.selectedIds,
    required this.selectionMode,
    required this.useRelativeDayLabels,
    required this.onTap,
    required this.onLongPress,
    required this.onSwipeDelete,
    this.onTagTap,
  });

  final List<DayGroup> groups;
  final String currencySymbol;
  final List<Map<String, dynamic>> customCategories;
  final Set<String> selectedIds;
  final bool selectionMode;
  final bool useRelativeDayLabels;
  final ValueChanged<TransactionModel> onTap;
  final ValueChanged<TransactionModel> onLongPress;
  final ValueChanged<TransactionModel> onSwipeDelete;
  final ValueChanged<String>? onTagTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rows = <Object>[for (final g in groups) ...[g, ...g.items]];
    return SliverList.builder(
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final row = rows[i];
        if (row is DayGroup) {
          return DateGroupHeader(
            date: row.day,
            net: row.net,
            currencySymbol: currencySymbol,
            useRelativeLabels: useRelativeDayLabels,
          );
        }
        final tx = row as TransactionModel;
        final tile = TransactionTile(
          title: tx.title,
          subtitle: '${tx.category} · ${DateFormat('h:mm a').format(tx.date)}',
          amount: tx.amount,
          type: tx.type == 'income' ? MoneyType.income : MoneyType.expense,
          icon: getCategoryIconByName(tx.category, customCategories),
          iconColor: getCategoryColor(tx.category, customCategories),
          currencySymbol: currencySymbol,
          tags: tx.tags,
          selected: selectedIds.contains(tx.id),
          selectionMode: selectionMode,
          onTap: () => onTap(tx),
          onLongPress: () => onLongPress(tx),
          onTagTap: onTagTap,
        );
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: selectionMode
              ? tile
              : Dismissible(
                  key: ValueKey(tx.id),
                  direction: DismissDirection.endToStart,
                  onDismissed: (_) => onSwipeDelete(tx),
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: AppSpacing.xxl),
                    decoration: BoxDecoration(
                      color: colors.danger,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(Icons.delete_outline, color: colors.onPrimary),
                  ),
                  child: tile,
                ),
        );
      },
    );
  }
}
```
- [ ] **Step 4: Run** PASS (real output). If a swiped `Dismissible` leaves a "dismissed widget still in tree" error because the test host does not remove the item, make the swipe callback in the test rebuild without the item or assert before `pumpAndSettle` — fix the test, not the widget. Analyze 0; grep clean.
- [ ] **Step 5: Commit** `git commit -m "feat: add TransactionGroupedSliver"`

---

## Task 22: Shared income/expense list screen

**Files:** Create `lib/screens/transaction_type_list_screen.dart`; Rewrite `lib/screens/income_list_screen.dart`, `lib/screens/expense_list_screen.dart`

The two old screens are near-identical (search, month summary, grouped list, long-press selection, confirm-delete). One screen parameterized by type replaces both; the two files keep their class names and `const` constructors so `lib/main.dart` routes (`/income_list`, `/expense_list`) are untouched.

**Interfaces — Consumes:** `AppScaffold`, `AppTopBar.standard`/`.selection` (`lib/widgets/layout/app_top_bar.dart`; selection is `AppTopBar.selection({required int count, required VoidCallback onClose, required VoidCallback onSelectAll, required VoidCallback onDelete})`), `StatCard`, `SearchField`, `EmptyState`, `SkeletonListTile`, `TransactionGroupedSliver`, `groupByDay`, `showConfirmDialog`, `showTopToast`, `EditTransactionScreen`, providers.

**Interfaces — Produces:** `TransactionTypeListScreen({required String type})` where `type` is `'income'` or `'expense'`.

Strings preserved from the old files:

| | income | expense |
|---|---|---|
| top bar title | `Income` | `Expenses` |
| dialog title | `Delete income` | `Delete expenses` |
| dialog message n=1 / n>1 | `Delete this income entry?` / `Delete $n income entries?` | `Delete this expense?` / `Delete $n expenses?` |
| toasts after delete | `1 entry deleted` / `$n entries deleted` (both types); on failure `txProvider.error` if non-null |
| swipe delete toast | `<title> deleted` (both) |
| summary label | `<MONTH> INCOME` (upper-case month name) | `<MONTH> EXPENSES` |
| empty title | `No income recorded` | `No expenses recorded` |
| empty action | `Add Income` -> `/add_income` | `Add Expense` -> `/add_expense` |

- [ ] **Step 1: Create the screen:**

```dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/auth_provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/transaction_grouping.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/skeleton_loader.dart';
import '../widgets/inputs/search_field.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/stat_card.dart';
import '../widgets/transactions/transaction_grouped_sliver.dart';
import 'edit_transaction.dart';

class TransactionTypeListScreen extends StatefulWidget {
  const TransactionTypeListScreen({super.key, required this.type});

  final String type;

  @override
  State<TransactionTypeListScreen> createState() => _TransactionTypeListScreenState();
}

class _TransactionTypeListScreenState extends State<TransactionTypeListScreen> {
  final _search = TextEditingController();
  String _query = '';
  final Set<String> _selectedIds = {};

  bool get _isIncome => widget.type == 'income';
  bool get _selectionActive => _selectedIds.isNotEmpty;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _exitSelection() => setState(_selectedIds.clear);

  List<TransactionModel> _filtered(TransactionProvider p) {
    var list = List<TransactionModel>.from(_isIncome ? p.incomeList : p.expenses);
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list
          .where((t) =>
              t.title.toLowerCase().contains(q) ||
              t.category.toLowerCase().contains(q) ||
              t.notes.toLowerCase().contains(q))
          .toList();
    }
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  void _toggle(TransactionModel tx) => setState(() {
        if (!_selectedIds.add(tx.id)) _selectedIds.remove(tx.id);
      });

  Future<void> _deleteSelected(TransactionProvider txProvider) async {
    final n = _selectedIds.length;
    if (n == 0) return;
    final ok = await showConfirmDialog(
      context,
      title: _isIncome ? 'Delete income' : 'Delete expenses',
      message: n == 1
          ? (_isIncome ? 'Delete this income entry?' : 'Delete this expense?')
          : (_isIncome ? 'Delete $n income entries?' : 'Delete $n expenses?'),
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final success = await txProvider.deleteTransactions(_selectedIds.toList());
    if (!mounted) return;
    setState(_selectedIds.clear);
    if (success) {
      showTopToast(context, n == 1 ? '1 entry deleted' : '$n entries deleted');
    } else if (txProvider.error != null) {
      showTopToast(context, txProvider.error!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final txProvider = Provider.of<TransactionProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final customCats = Provider.of<CategoryProvider>(context).customCategories;
    final filtered = _filtered(txProvider);
    final month = DateFormat('MMMM').format(txProvider.selectedMonth).toUpperCase();
    final total = _isIncome ? txProvider.totalIncome : txProvider.totalExpenses;
    final loading = txProvider.isLoading && txProvider.transactions.isEmpty;

    return PopScope(
      canPop: !_selectionActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectionActive) _exitSelection();
      },
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: _selectionActive
            ? AppTopBar.selection(
                count: _selectedIds.length,
                onClose: _exitSelection,
                onSelectAll: () => setState(() => _selectedIds.addAll(filtered.map((t) => t.id))),
                onDelete: () => _deleteSelected(txProvider),
              )
            : AppTopBar.standard(title: _isIncome ? 'Income' : 'Expenses'),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: StatCard(
                    icon: _isIncome ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                    label: _isIncome ? '$month INCOME' : '$month EXPENSES',
                    amount: total,
                    type: _isIncome ? MoneyType.income : MoneyType.expense,
                    currencySymbol: auth.currencySymbol,
                    trendText: '${filtered.length} transaction${filtered.length == 1 ? '' : 's'}',
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: SearchField(
                    controller: _search,
                    hint: _isIncome ? 'Search income' : 'Search expenses',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
              ),
              if (loading)
                SliverList.builder(itemCount: 6, itemBuilder: (_, __) => const SkeletonListTile())
              else if (filtered.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: _query.isNotEmpty
                        ? EmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'No matches for "$_query"',
                            actionLabel: 'Clear search',
                            onAction: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          )
                        : EmptyState(
                            icon: Icons.receipt_long_outlined,
                            title: _isIncome ? 'No income recorded' : 'No expenses recorded',
                            subtitle: _isIncome
                                ? 'Add your first income to get started'
                                : 'Add your first expense to get started',
                            actionLabel: _isIncome ? 'Add Income' : 'Add Expense',
                            onAction: () => Navigator.pushNamed(context, _isIncome ? '/add_income' : '/add_expense'),
                          ),
                  ),
                )
              else
                TransactionGroupedSliver(
                  groups: groupByDay(filtered),
                  currencySymbol: auth.currencySymbol,
                  customCategories: customCats,
                  selectedIds: _selectedIds,
                  selectionMode: _selectionActive,
                  useRelativeDayLabels: txProvider.isViewingCurrentMonth,
                  onTap: (tx) => _selectionActive
                      ? _toggle(tx)
                      : Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => EditTransactionScreen(transaction: tx)),
                        ),
                  onLongPress: (tx) => setState(() => _selectedIds.add(tx.id)),
                  onSwipeDelete: (tx) {
                    txProvider.deleteTransaction(tx.id);
                    showTopToast(context, '${tx.title} deleted');
                  },
                ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.huge)),
            ],
          ),
        ),
      ),
    );
  }
}
```
- [ ] **Step 2: Rewrite `income_list_screen.dart`:**

```dart
import 'package:flutter/material.dart';
import 'transaction_type_list_screen.dart';

class IncomeListScreen extends StatelessWidget {
  const IncomeListScreen({super.key});

  @override
  Widget build(BuildContext context) => const TransactionTypeListScreen(type: 'income');
}
```
and `expense_list_screen.dart` the same with class `ExpenseListScreen` and `type: 'expense'`.
- [ ] **Step 3: Verify.** `flutter analyze lib/screens/transaction_type_list_screen.dart lib/screens/income_list_screen.dart lib/screens/expense_list_screen.dart` 0 issues; `grep -nE "Color\(0x|fontSize:|Colors\." lib/screens/transaction_type_list_screen.dart` prints nothing; `flutter test` only the known failure.
- [ ] **Step 4: Behavior checklist (report present/absent with lines):** the strings in the table; `deleteTransactions` and `deleteTransaction` calls; PopScope exits selection first; long-press selects; tile tap edits when not selecting; provider filtering (`incomeList`/`expenses`, search across title/category/notes, sort by date desc); `isViewingCurrentMonth` drives relative day labels.
- [ ] **Step 5: Commit** `git add lib/screens && git commit -m "feat: redesign income and expense lists on one shared screen"`

---

## Task 23: Transactions History screen

**Files:** Modify `lib/widgets/floating_nav_bar.dart` (add constant only); Rewrite `lib/screens/transactions_history.dart`

**Interfaces — Consumes:** everything from Task 22, plus `FilterChipRow`, `ActiveFilterBanner`, `FloatingNavBar`, `RootBackHandler`, `AppTopBar.large`.

**Interfaces — Produces:** `const double kFloatingNavBarClearance = 110;` (top level in `lib/widgets/floating_nav_bar.dart`).

Preserved: route arguments (a `String` category name sets the category filter; a `Map` with `'type'` = `'income'`/`'expense'` sets the type chip), search over title/category/notes, All/Expenses/Income chips (index 0/1/2), category filter, tag filter (tapping a tag toggles it), long-press selection, swipe delete with `<title> deleted` toast, edit via tile tap (`MaterialPageRoute` to `EditTransactionScreen`), bulk delete toast `<n> transaction(s) deleted`, `PopScope` + `RootBackHandler` nesting, `FloatingNavBar(currentIndex: 1)`.
Changed on purpose (spec §10 "08 — History"): the month gradient card with "% vs last month" is replaced by an In/Out summary strip for the filtered results (the month comparison belongs to Analytics); the dead calendar icon is removed; tile tap edits (the old pencil button is gone); bulk delete now asks for confirmation (the income/expense lists already did); amounts use the user's currency symbol (the old tiles hardcoded `$`).

- [ ] **Step 1:** In `lib/widgets/floating_nav_bar.dart` add above the class: `const double kFloatingNavBarClearance = 110;`
- [ ] **Step 2: Rewrite the screen:**

```dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/auth_provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../utils/transaction_grouping.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/skeleton_loader.dart';
import '../widgets/floating_nav_bar.dart';
import '../widgets/inputs/active_filter_banner.dart';
import '../widgets/inputs/filter_chip_row.dart';
import '../widgets/inputs/search_field.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/stat_card.dart';
import '../widgets/root_back_handler.dart';
import '../widgets/transactions/transaction_grouped_sliver.dart';
import 'edit_transaction.dart';

class TransactionsHistoryScreen extends StatefulWidget {
  const TransactionsHistoryScreen({super.key});

  @override
  State<TransactionsHistoryScreen> createState() => _TransactionsHistoryScreenState();
}

class _TransactionsHistoryScreenState extends State<TransactionsHistoryScreen> {
  int _filterIndex = 0;
  String _query = '';
  String? _categoryFilter;
  String? _tagFilter;
  final Set<String> _selectedIds = {};
  final _search = TextEditingController();

  bool get _selectionActive => _selectedIds.isNotEmpty;
  bool get _hasFilters => _query.isNotEmpty || _categoryFilter != null || _tagFilter != null || _filterIndex != 0;

  void _exitSelection() => setState(_selectedIds.clear);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String && _categoryFilter == null) {
      _categoryFilter = args;
    } else if (args is Map<String, dynamic> && _filterIndex == 0) {
      final type = args['type'] as String?;
      if (type == 'income') _filterIndex = 2;
      if (type == 'expense') _filterIndex = 1;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<TransactionModel> _filtered(TransactionProvider p) {
    var list = switch (_filterIndex) {
      1 => p.expenses,
      2 => p.incomeList,
      _ => p.transactions,
    };
    if (_categoryFilter != null) list = list.where((t) => t.category == _categoryFilter).toList();
    if (_tagFilter != null) list = list.where((t) => t.tags.contains(_tagFilter)).toList();
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list
          .where((t) =>
              t.title.toLowerCase().contains(q) ||
              t.category.toLowerCase().contains(q) ||
              t.notes.toLowerCase().contains(q))
          .toList();
    }
    return List<TransactionModel>.from(list)..sort((a, b) => b.date.compareTo(a.date));
  }

  void _clearFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _categoryFilter = null;
      _tagFilter = null;
      _filterIndex = 0;
    });
  }

  Future<void> _deleteSelected(TransactionProvider p) async {
    final n = _selectedIds.length;
    if (n == 0) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Delete transactions',
      message: n == 1 ? 'Delete this transaction?' : 'Delete $n transactions?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final success = await p.deleteTransactions(_selectedIds.toList());
    if (!mounted) return;
    setState(_selectedIds.clear);
    showTopToast(
      context,
      success ? '$n transaction${n == 1 ? '' : 's'} deleted' : (p.error ?? 'Failed to delete transactions'),
      isError: !success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final txProvider = Provider.of<TransactionProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final customCats = Provider.of<CategoryProvider>(context).customCategories;
    final filtered = _filtered(txProvider);
    final symbol = auth.currencySymbol;
    final totalIn = filtered.where((t) => t.type == 'income').fold(0.0, (s, t) => s + t.amount);
    final totalOut = filtered.where((t) => t.type == 'expense').fold(0.0, (s, t) => s + t.amount);
    final loading = txProvider.isLoading && txProvider.transactions.isEmpty;

    return PopScope(
      canPop: !_selectionActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectionActive) _exitSelection();
      },
      child: RootBackHandler(
        child: Scaffold(
          backgroundColor: colors.background,
          appBar: _selectionActive
              ? AppTopBar.selection(
                  count: _selectedIds.length,
                  onClose: _exitSelection,
                  onSelectAll: () => setState(() => _selectedIds.addAll(filtered.map((t) => t.id))),
                  onDelete: () => _deleteSelected(txProvider),
                )
              : const AppTopBar.large(title: 'History'),
          body: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Text(
                        DateFormat('MMMM yyyy').format(txProvider.selectedMonth),
                        style: AppTypography.labelMedium.copyWith(color: colors.textSecondary),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                        child: Row(
                          children: [
                            Expanded(
                              child: StatCard(
                                icon: Icons.arrow_downward_rounded,
                                label: 'IN',
                                amount: totalIn,
                                type: MoneyType.income,
                                currencySymbol: symbol,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: StatCard(
                                icon: Icons.arrow_upward_rounded,
                                label: 'OUT',
                                amount: totalOut,
                                type: MoneyType.expense,
                                currencySymbol: symbol,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SearchField(
                        controller: _search,
                        hint: 'Search transactions',
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: FilterChipRow(
                        labels: const ['All', 'Expenses', 'Income'],
                        selectedIndex: _filterIndex,
                        onSelected: (i) => setState(() => _filterIndex = i),
                      ),
                    ),
                    if (_categoryFilter != null)
                      SliverToBoxAdapter(
                        child: ActiveFilterBanner(
                          label: _categoryFilter!,
                          icon: getCategoryIconByName(_categoryFilter!, customCats),
                          color: getCategoryColor(_categoryFilter!, customCats),
                          onClear: () => setState(() => _categoryFilter = null),
                        ),
                      ),
                    if (_tagFilter != null)
                      SliverToBoxAdapter(
                        child: ActiveFilterBanner(
                          label: '#$_tagFilter',
                          onClear: () => setState(() => _tagFilter = null),
                        ),
                      ),
                    if (loading)
                      SliverList.builder(itemCount: 6, itemBuilder: (_, __) => const SkeletonListTile())
                    else if (filtered.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: _hasFilters
                              ? EmptyState(
                                  icon: Icons.search_off_rounded,
                                  title: 'No matches found',
                                  subtitle: 'Try changing your search or filters',
                                  actionLabel: 'Clear filters',
                                  onAction: _clearFilters,
                                )
                              : EmptyState(
                                  icon: Icons.receipt_long_outlined,
                                  title: 'No transactions yet',
                                  subtitle: 'Add your first expense to get started',
                                  actionLabel: 'Add Expense',
                                  onAction: () => Navigator.pushNamed(context, '/add_expense'),
                                ),
                        ),
                      )
                    else
                      TransactionGroupedSliver(
                        groups: groupByDay(filtered),
                        currencySymbol: symbol,
                        customCategories: customCats,
                        selectedIds: _selectedIds,
                        selectionMode: _selectionActive,
                        useRelativeDayLabels: txProvider.isViewingCurrentMonth,
                        onTap: (tx) => _selectionActive
                            ? setState(() {
                                if (!_selectedIds.add(tx.id)) _selectedIds.remove(tx.id);
                              })
                            : Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => EditTransactionScreen(transaction: tx)),
                              ),
                        onLongPress: (tx) => setState(() => _selectedIds.add(tx.id)),
                        onSwipeDelete: (tx) {
                          txProvider.deleteTransaction(tx.id);
                          showTopToast(context, '${tx.title} deleted');
                        },
                        onTagTap: (tag) => setState(() => _tagFilter = _tagFilter == tag ? null : tag),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: kFloatingNavBarClearance)),
                  ],
                ),
              ),
              const FloatingNavBar(currentIndex: 1),
            ],
          ),
        ),
      ),
    );
  }
}
```
- [ ] **Step 3: Verify.** `flutter analyze lib/screens/transactions_history.dart lib/widgets/floating_nav_bar.dart` 0; `grep -nE "Color\(0x|fontSize:|Colors\." lib/screens/transactions_history.dart` prints nothing; `flutter test` only the known failure; `wc -l lib/screens/transactions_history.dart` under 300.
- [ ] **Step 4: Behavior checklist (present/absent with lines):** route-argument handling, the three filter types, search fields, tag toggle, category banner, selection + `RootBackHandler`/`PopScope`, `deleteTransactions`/`deleteTransaction` calls and toasts, `FloatingNavBar(currentIndex: 1)`, empty vs no-match vs loading states, `/add_expense` action.
- [ ] **Step 5: Commit** `git commit -m "feat: redesign transactions history"`

---

## Task 24: Repair the smoke test (bounded investigation)

**Files:** Modify `test/widget_test.dart` (and `pubspec.yaml` dev dependencies only if required)

`test/widget_test.dart` fails because `ExpenseTrackerApp` builds providers whose services read `FirebaseFirestore.instance` / `FirebaseAuth.instance`, and Firebase is not initialized in tests. It is the only route to screen-level tests, so try to fix it, but keep the effort bounded.

- [ ] **Step 1:** Run `flutter test test/widget_test.dart` and read the real failure.
- [ ] **Step 2:** Try Firebase core mocks: `import 'package:firebase_core_platform_interface/test.dart';` (add `firebase_core_platform_interface` under `dev_dependencies` if `flutter analyze` says it is not a direct dependency), then in `main()` of the test: `TestWidgetsFlutterBinding.ensureInitialized(); setupFirebaseCoreMocks(); await Firebase.initializeApp();` before pumping `ExpenseTrackerApp(themeProvider: ThemeProvider())`.
- [ ] **Step 3:** If the app now builds and shows the splash (assert `find.text('COSTLY')`, or another text the splash actually renders — read `splash_screen.dart` — and pump past the splash timers: `await tester.pump(const Duration(seconds: 4)); await tester.pump();`), keep it and commit `git commit -m "test: repair app smoke test with Firebase core mocks"`.
- [ ] **Step 4:** If it still fails after two focused attempts (for example `FirebaseAuth`/`FirebaseFirestore` need platform mocks that do not exist), STOP. Leave `test/widget_test.dart` unchanged, `git checkout -- pubspec.yaml pubspec.lock`, and report BLOCKED with the exact error and what you tried. Do not delete or weaken the test.

---

## Task 25: Final verification

**Files:** none (verification only; fix nothing here — report findings)

- [ ] **Step 1:** `flutter analyze` (whole project). Report the count. Then run `flutter analyze 2>&1 | grep -E "lib.(theme|widgets|utils.(top_toast|transaction_grouping)|screens.(add_expense|add_income|edit_transaction|transactions_history|income_list_screen|expense_list_screen|transaction_type_list_screen))|test.(theme|widgets|utils)"` — must print nothing.
- [ ] **Step 2:** `flutter test` (whole project). Report passed/failed counts; the only allowed failure is the smoke test if Task 24 was BLOCKED.
- [ ] **Step 3: Constraint greps** (each must print nothing):
  - `grep -rnE "Color\(0x" lib/screens/add_expense.dart lib/screens/add_income.dart lib/screens/edit_transaction.dart lib/screens/transactions_history.dart lib/screens/income_list_screen.dart lib/screens/expense_list_screen.dart lib/screens/transaction_type_list_screen.dart lib/widgets/transactions lib/widgets/inputs lib/widgets/feedback lib/widgets/layout lib/widgets/money lib/widgets/progress lib/widgets/tag_input_field.dart lib/utils/top_toast.dart`
  - `grep -rnE "fontSize:" <the same paths>`
  - `grep -rn "toStringAsFixed(2)" lib/widgets lib/screens/transactions_history.dart lib/screens/transaction_type_list_screen.dart` (money must go through `AppMoneyFormat.currency` / `MoneyText`; `AmountInput` prefill in `transaction_form.dart` is the one allowed hit — it formats an edit-field value, not a display amount)
- [ ] **Step 4: Route and behavior audit.** Confirm `lib/main.dart` still routes `/add_expense`, `/add_income`, `/transactions_history`, `/income_list`, `/expense_list` to the same class names; confirm `grep -rn "EditTransactionScreen(" lib` call sites compile.
- [ ] **Step 5: Report** a table of the six screens with: lines before/after (`git diff --stat` against the commit before this plan), and any Behavior-checklist item from Tasks 19, 20, 22, 23 that was reported absent.
