# Transactions Batch Redesign — Design

**Implements:** `docs/design/costly-redesign-prompt.md` sections 4-10 for the Transactions screens, on top of the theme and widget foundation shipped in v2.4 (`docs/superpowers/plans/2026-09-18-costly-redesign-theme-auth-home.md`).

## Scope

Redesign six screens using the shared design system, keeping every feature, field, provider call and route argument unchanged:

- `lib/screens/add_expense.dart` (`/add_expense`)
- `lib/screens/add_income.dart` (`/add_income`)
- `lib/screens/edit_transaction.dart` (pushed with a `TransactionModel` argument)
- `lib/screens/transactions_history.dart` (`/transactions_history`, optional category-name argument)
- `lib/screens/income_list_screen.dart` (`/income_list`)
- `lib/screens/expense_list_screen.dart` (`/expense_list`)

Out of scope: Analytics, Profile, Budget, Recurring, Savings Goals, Debts, Notifications, Edit Profile (later plans).

Delivered as one plan, ordered so each screen lands independently: hardening, shared widgets, forms, lists.

## Lessons carried over from the previous run's final review

These become explicit task requirements, not suggestions:

1. **Formatting parity.** Money is formatted with `NumberFormat.currency(symbol: '$symbol ', decimalDigits: 2)`, matching the untouched screens. One shared helper is the single source; no widget builds its own string.
2. **Touch targets.** Every tappable control is at least 48x48dp, built into the shared widget rather than patched per screen. Remember: `Center` does not grow a child, so the `GestureDetector` must be the outer widget wrapping the sized box.
3. **No hardcoded hex, no magic font sizes.** Colors come from `AppColors`, spacing/radius from `AppSpacing`/`AppRadius`. Each task ends with a grep check on the files it touched.
4. **Every dialog, sheet and picker is enumerated as its own task** (see inventory below), so none is left in the old style.
5. **Full ColorScheme mapping.** The untouched screens read `onSurface`, `surfaceContainer*`, `error`, `outline`; those must come from `AppColors`, not seed-generated tones.
6. **Verify with real output.** `flutter analyze` and `flutter test` are run for real per task (Flutter is at `C:\flutter\bin`). Test assertions that encode formatting are derived from actual output, not hand-computed.

## Foundation hardening (first tasks)

- `AppTheme` maps the full `ColorScheme` (`onSurface`, `onSurfaceVariant`, `surfaceContainerLow/High/Highest`, `error`, `outline`, `outlineVariant`, `primaryContainer`) from `AppColors`.
- `AppButton`: disabled state dims the label and border as well as the background for outline, text and google variants.
- `AppMoneyFormat.currency(symbol, {decimalDigits})` is added and used by `MoneyText`, `BalanceHeroCard`, `ProgressBarWithLabel` (replacing their local `NumberFormat` calls).
- `BalanceHeroCard`: remove the unused month-stepper params, since the screen owns the stepper.

## New shared widgets

Only what these six screens consume. Each is presentation-only with no provider coupling.

| Widget | Purpose | Consumed by |
|---|---|---|
| `AmountInput` | Large centered amount field with currency prefix and type tint | forms |
| `CategorySelector` | Horizontal chips (icon + name), trailing "+ New", long-press to edit/delete | forms |
| `CategoryEditorSheet` | Name, icon grid, color swatches, live preview; add and edit modes | forms |
| `SegmentedToggle<T>` | 2-3 segment pill with sliding indicator | edit form, list filters |
| `DateField` | Read-only field opening the date picker, with Today/Yesterday chips | forms |
| `TagInputField` | Restyled in place, same `tags` / `onChanged` API | forms |
| `SearchField` | Pill search input with clear button | history |
| `FilterChipRow` | Horizontal chips with active state | history |
| `ActiveFilterBanner` | "Filtered by #tag" pill with clear | history |
| `DateGroupHeader` | "Today" / "Yesterday" / "Mon, 14 Sep" with daily net | all lists |
| `ConfirmDialog` | Title, message, cancel + confirm, destructive variant | forms, lists |
| `AppBottomSheet` | Drag handle, title, scrollable body, sticky action | category editor |
| `showTopToast` (restyled in place) | Same signature, token colors | forms, lists |

`AppTopBar.selection` and `TransactionTile`'s selection mode already exist and are reused. `SegmentedToggle` is used by the edit form only.

## Forms: one shared `TransactionForm`

`TransactionForm` is a stateful widget parameterized by transaction type and an optional initial `TransactionModel`. It owns: amount, title, category selection, date, tags, notes ("+ Add note"), validation, save button, and the category add/edit/delete flows. It calls back with the built `TransactionModel` on save; the wrapper screens keep the provider calls.

- `add_expense.dart` and `add_income.dart` become thin wrappers: choose the type, call `TransactionProvider.addExpense` / `addIncome`, show the success toast. (No budget-exceeded alert exists in the current code, so none is added.)
- `edit_transaction.dart` wraps the same form with the initial transaction, an Expense/Income `SegmentedToggle`, and `updateTransaction`. It gains tag editing and category edit/delete (long-press a custom category) as a superset of today's behavior; it does not gain a delete action, which the lists already provide.
- Routes, route arguments, toast texts, and provider method calls are unchanged.
- Unsaved-changes warning on back when the form is dirty.

## Lists: shared behavior

History, Income List and Expense List share a `TransactionGroupedSliver` widget (and Income/Expense share one `TransactionTypeListScreen`): `DateGroupHeader` groups, `TransactionTile` rows, long-press selection, checkbox state, and `AppTopBar.selection` (count, Select All, Delete). Back exits selection instead of leaving the screen. Delete uses `ConfirmDialog` then a toast with Undo. A deleted document cannot be restored, so Undo re-creates the transactions with new ids (`TransactionProvider.restoreTransactions`); if any fail, the toast is replaced by an error toast saying how many.

- **History:** search, type filter chips (All/Expenses/Income), category filter (route argument) and tag filter with `ActiveFilterBanner`, an In/Out summary strip for the filtered results (replaces the month gradient card with % vs last month, which belongs to Analytics), empty / no-match / skeleton states. The old no-op calendar icon is removed and bulk delete gains a confirmation.
- **Income List / Expense List:** month total card with a transaction count, search, grouped list, empty and no-match states. No mini trend chart (charts are out of scope for this batch).
- Provider filtering logic (`_getFilteredTransactions`, `_getFiltered`) is preserved.

## Dialog, sheet and picker inventory (each is a plan task)

| Screen | Items to redesign |
|---|---|
| Add Expense | amount input sheet (`_showAmountInput`, replaced by the inline `AmountInput`), add-category dialog, delete-category dialog, date picker |
| Add Income | add-category dialog, delete-category dialog, date picker |
| Edit Transaction | add-category dialog, edit-category dialog, date picker, delete-transaction confirm |
| Income List / Expense List | delete-selected confirm dialog |
| History | bulk-delete flow, tag-filter banner, date-range filter |

The category add/edit/delete dialogs collapse into `CategoryEditorSheet` and `ConfirmDialog`.

## Testing

- Widget tests for each new shared widget (behavior, not just rendering).
- `TransactionForm`: validation, dirty-state back warning, save callback payload.
- Screens themselves are verified by `flutter analyze`, the full test suite, and a per-screen checklist (routes, providers, toasts, dialogs preserved). The pre-existing `test/widget_test.dart` Firebase failure is fixed by a task in this plan (Firebase test setup), since it is the only route to screen-level tests.

## Success criteria

- All six screens render with the new design in light and dark mode.
- No hardcoded hex or off-scale font sizes in touched files.
- Money output matches the untouched screens for the same value.
- `flutter analyze` shows 0 issues in touched files; `flutter test` is fully green including the repaired smoke test.
- Every route, provider call and toast text listed above still works.
