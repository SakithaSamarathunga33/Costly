# Colour System (Purple as Accent) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make purple Costly's accent instead of its whole visual language, and show expenses in an accessible soft red.

**Architecture:** Change the colour tokens in `AppColors` and add one `washGradient` getter. Then switch each component family from purple *fills* (gradient) to purple *tints* (`primaryContainer` + `lavender`) or to neutral. No layout changes. Every component reads tokens through `context.colors`, so token edits spread on their own; per-widget edits only move a widget from one token to another.

**Tech Stack:** Flutter 3.47, Dart, `flutter_test`. No new dependencies.

**Spec:** `docs/superpowers/specs/2026-10-05-colour-system-design.md`

## Global Constraints

- `primary` = `#7046B8` in both themes; `primaryContainer` light = `#EEE7F8`, dark = `#2A2140` (unchanged).
- `income` light = `#13775C`, dark = `#34D399` (unchanged).
- `expense` light = `#B93A43`, dark = `#FF8A8F`. `danger` stays `#D40008` / `#FF6467` and means over budget only.
- `washGradient`: light `#FFFFFF → #EEE7F8`, dark `surface → #2A2140`, from top-left to bottom-right.
- Every text token reaches 4.5:1 on `surface` and `background` (WCAG AA); glyphs reach 3:1.
- Every amount keeps its sign ("−" / "+"); colour is never the only signal.
- Purple is allowed only as: solid `primary` on the primary button, the FAB and the Add Expense quick action; `primaryContainer` fill + `lavender` ink on active and selected states; `lavender` ink on links and focus; data colour on the balance chart, budget bars under 80% and goal rings (rings and avatar initials keep `pillGradient`); the splash and the profile-card aurora are unchanged.
- Red and green are never decorative. A money colour used only as a decorative tone moves to a category-pool tone through `categoryTone`: rose `0xFFFB7185`, teal `0xFF2DD4BF`.
- **Commits:** the working tree already holds other uncommitted work on `main`. Do not commit unless the user has asked. Each task lists its commit step, with exact files, for when they do.
- Commands: run `flutter test <file>` per task. Before the final task, run `flutter analyze` and then the full `flutter test`.

## Review Focus

1. Light-mode balance card: any `Colors.white` left in `balance_hero_card.dart` becomes white text on a white wash, i.e. invisible. Expected: no `Text` in the card is white, including with the balance hidden. Test in Task 5.
2. Disabled primary button: when it loses its purple fill it must still look disabled, not like a neutral enabled button. Expected: a disabled primary button paints `surfaceVariant`, not `primary`. Test in Task 3.
3. Tinted segmented toggle (the add sheet's Expense / Income switch uses `iconColor`, not `filled`): it must keep its own tint after the `filled` change. Test in Task 4.
4. Transfers: amounts with `MoneyType.transfer` stay `textPrimary`, never soft red. Test in Task 2.
5. Dark mode `lavender` on `primaryContainer` (active nav pill, selected toggle) must stay ≥ 4.5:1. Already pinned by `contrast_test.dart` ("lavender on container"); Task 1 keeps it green.

---

### Task 1: Tokens

**Files:**
- Modify: `lib/theme/app_colors.dart` (the `AppColors.light()` / `AppColors.dark()` factories, plus a new getter after `pillGradient`)
- Test: `test/theme/app_colors_test.dart`, `test/theme/app_theme_test.dart`, `test/theme/contrast_test.dart`

**Interfaces:**
- Produces: `LinearGradient get washGradient` on `AppColors`; new token values used by every later task.

- [ ] **Step 1: Write the failing tests**

In `test/theme/app_colors_test.dart`, change both `expect(c.primary, const Color(0xFF6C43A8));` lines (light test ~line 9, dark test ~line 29) to:

```dart
    expect(c.primary, const Color(0xFF7046B8));
```

In `test/theme/app_theme_test.dart` lines 18-19, change `0xFF6C43A8` to `0xFF7046B8` on both lines.

Append inside `main()` of `test/theme/app_colors_test.dart`:

```dart
  test('expenses are a soft red, separate from the over-budget red', () {
    final l = AppColors.light(), d = AppColors.dark();
    expect(l.expense, const Color(0xFFB93A43));
    expect(d.expense, const Color(0xFFFF8A8F));
    expect(l.income, const Color(0xFF13775C));
    expect(l.primaryContainer, const Color(0xFFEEE7F8));
    expect(l.expense, isNot(l.danger));
    expect(d.expense, isNot(d.danger));
  });

  test('the wash gradient runs from the card to the brand tint', () {
    expect(AppColors.light().washGradient.colors,
        const [Color(0xFFFFFFFF), Color(0xFFEEE7F8)]);
    final d = AppColors.dark();
    expect(d.washGradient.colors, [d.surface, const Color(0xFF2A2140)]);
  });
```

- [ ] **Step 2: Run the tests and watch them fail**

Run: `flutter test test/theme/app_colors_test.dart test/theme/app_theme_test.dart`
Expected: FAIL. `primary` is `0xFF6C43A8`, `expense` is `0xFFD40008`, and `washGradient` is undefined (compile error).

- [ ] **Step 3: Implement**

In `lib/theme/app_colors.dart`, `AppColors.light()`:

```dart
        primary: Color(0xFF7046B8),
        ...
        primaryContainer: Color(0xFFEEE7F8),
        ...
        income: Color(0xFF13775C),
        expense: Color(0xFFB93A43),
        ...
        success: Color(0xFF13775C),
```

`AppColors.dark()`:

```dart
        primary: Color(0xFF7046B8),
        ...
        expense: Color(0xFFFF8A8F),
```

Leave every other value as it is, including `danger`. Update the doc comment on `primary` to read `/// Brand purple (#7046B8). Identical in both themes — only the surfaces around it move.`

After the `pillGradient` getter, add:

```dart
  /// The balance card's signature wash: the card surface easing into the
  /// brand tint. Purple stays an accent; the figure on it uses dark ink.
  LinearGradient get washGradient => LinearGradient(
        colors: isDark
            ? [surface, const Color(0xFF2A2140)]
            : const [Color(0xFFFFFFFF), Color(0xFFEEE7F8)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
```

- [ ] **Step 4: Run all theme tests**

Run: `flutter test test/theme/`
Expected: PASS. `contrast_test.dart` already checks that `income` and `expense` reach 4.5:1 on `background` and `surface`, that `onPrimary` on `primary` reaches 4.5:1, and that `lavender` on `primaryContainer` reaches 4.5:1. All must stay green with the new values (`#B93A43` 5.6:1, `#13775C` 5.5:1, `#FF8A8F` 8.1:1, white on `#7046B8` 6.45:1).

- [ ] **Step 5: Commit (only if the user asked)**

```bash
git add lib/theme/app_colors.dart test/theme/app_colors_test.dart test/theme/app_theme_test.dart
git commit -m "feat(theme): purple-as-accent tokens, soft red expenses, wash gradient"
```

---

### Task 2: Expense amounts in soft red

**Files:**
- Modify: `lib/widgets/money/transaction_tile.dart:128-129`
- Test: `test/widgets/money/transaction_tile_test.dart`

**Interfaces:**
- Consumes: `AppColors.expense` (Task 1).

- [ ] **Step 1: Write the failing tests**

Append inside `main()` of `test/widgets/money/transaction_tile_test.dart`, and add `import 'package:expense_tracker/theme/app_colors.dart';` at the top:

```dart
  Color amountColour(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!.color!;

  testWidgets('an expense amount is soft red, a transfer stays neutral',
      (tester) async {
    Future<void> pump(MoneyType type) => tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: TransactionTile(
              title: 'Groceries',
              subtitle: 'Food · Today',
              amount: 24.5,
              type: type,
              icon: Symbols.fastfood_rounded,
              iconColor: Colors.orange,
            ),
          ),
        ));
    await pump(MoneyType.expense);
    final colors = AppColors.light();
    expect(amountColour(tester, '− \$ 24.50'), colors.expense);
    await pump(MoneyType.transfer);
    expect(tester.widgetList<Text>(find.byType(Text)).map((t) => t.style?.color),
        isNot(contains(colors.expense)));
  });
```

- [ ] **Step 2: Run it and watch it fail**

Run: `flutter test test/widgets/money/transaction_tile_test.dart`
Expected: FAIL. The expense amount is `textPrimary` (`0xFF1B1922`), not `0xFFB93A43`. The amount is a plain `Text` rendered by `MoneyText` (`colorOverride: amountColor`, `transaction_tile.dart:294-299`), so `style.color` carries the colour.

- [ ] **Step 3: Implement**

In `lib/widgets/money/transaction_tile.dart`, replace

```dart
    final amountColor =
        widget.type == MoneyType.income ? colors.income : colors.textPrimary;
```

with

```dart
    // Soft red with "−" for expenses, green with "+" for income; transfers
    // move money between wallets, so they stay neutral.
    final amountColor = switch (widget.type) {
      MoneyType.income => colors.income,
      MoneyType.expense => colors.expense,
      _ => colors.textPrimary,
    };
```

- [ ] **Step 4: Run it and watch it pass**

Run: `flutter test test/widgets/money/`
Expected: PASS.

- [ ] **Step 5: Commit (only if the user asked)**

```bash
git add lib/widgets/money/transaction_tile.dart test/widgets/money/transaction_tile_test.dart
git commit -m "feat(ui): expense amounts in soft red"
```

---

### Task 3: Primary actions are solid purple, not gradient

**Files:**
- Modify: `lib/widgets/feedback/app_button.dart:131-138`
- Modify: `lib/widgets/feedback/app_fab.dart:69-80`
- Modify: `lib/widgets/layout/app_top_bar.dart:226-236` (the `gradient` circle button)
- Test: `test/widgets/feedback/app_button_test.dart`, `test/widgets/feedback/pill_and_fab_test.dart`

**Interfaces:**
- Consumes: `AppColors.primary`, `onPrimary`, `surfaceVariant`.

- [ ] **Step 1: Write the failing tests**

Append to `test/widgets/feedback/app_button_test.dart` (add `import 'package:expense_tracker/theme/app_colors.dart';` if missing):

```dart
  BoxDecoration fill(WidgetTester tester) => tester
      .widgetList<DecoratedBox>(find.descendant(
          of: find.byType(AppButton), matching: find.byType(DecoratedBox)))
      .map((d) => d.decoration)
      .whereType<BoxDecoration>()
      .first;

  testWidgets('primary button is solid brand purple; disabled is neutral',
      (tester) async {
    Future<void> pump(VoidCallback? onPressed) =>
        tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: AppButton(label: 'Save', onPressed: onPressed)),
        ));
    await pump(() {});
    expect(fill(tester).gradient, isNull);
    expect(fill(tester).color, AppColors.light().primary);
    await pump(null);
    expect(fill(tester).color, AppColors.light().surfaceVariant);
  });
```

Append to `test/widgets/feedback/pill_and_fab_test.dart`:

```dart
  testWidgets('AppFab is a solid brand-purple circle', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: AppFab(label: 'Add', onPressed: () {})),
    ));
    final box = tester
        .widgetList<Container>(find.descendant(
            of: find.byType(AppFab), matching: find.byType(Container)))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((d) => d.shape == BoxShape.circle);
    expect(box.gradient, isNull);
    expect(box.color, AppColors.light().primary);
  });
```

- [ ] **Step 2: Run them and watch them fail**

Run: `flutter test test/widgets/feedback/app_button_test.dart test/widgets/feedback/pill_and_fab_test.dart`
Expected: FAIL. `gradient` is `pillGradient`; `color` is null.

- [ ] **Step 3: Implement**

`lib/widgets/feedback/app_button.dart`, in the `BoxDecoration`:

```dart
              color: isPrimary
                  ? (off ? colors.surfaceVariant : colors.primary)
                  : bg,
              borderRadius: radius,
              border: border,
```

Delete the `gradient:` line and the `boxShadow:` glow (both `isPrimary && !off` branches). Update the class doc comment's "gradient primary (h56, r16, purple glow)" to "solid brand-purple primary (h56, r16)".

`lib/widgets/feedback/app_fab.dart`, in the circle `BoxDecoration`: replace `gradient: colors.pillGradient,` with `color: colors.primary,`, and soften the shadow colour to `colors.primary.withValues(alpha: 0.45)`. Update the doc comment's "Round gradient" to "Round brand-purple".

`lib/widgets/layout/app_top_bar.dart` (~line 226):

```dart
              color: gradient ? colors.primary : colors.surfaceVariant,
              border: gradient ? null : Border.all(color: colors.border),
```

Delete the `gradient: gradient ? colors.pillGradient : null,` line. Leave the `Colors.white` icon as it is (white on `#7046B8` is 6.45:1).

- [ ] **Step 4: Run and pass**

Run: `flutter test test/widgets/feedback/`
Expected: PASS.

- [ ] **Step 5: Commit (only if the user asked)**

```bash
git add lib/widgets/feedback/app_button.dart lib/widgets/feedback/app_fab.dart lib/widgets/layout/app_top_bar.dart test/widgets/feedback/app_button_test.dart test/widgets/feedback/pill_and_fab_test.dart
git commit -m "feat(ui): solid brand purple on primary actions, no gradient"
```

---

### Task 4: Selected states are a tint, not a fill

**Files:**
- Modify: `lib/widgets/inputs/segmented_toggle.dart:73-97,142-148`
- Modify: `lib/widgets/glass_bottom_nav.dart` (`_Pill` decoration ~309-320; `_Tab` ink ~420 and label colour ~469)
- Modify: `lib/widgets/inputs/category_selector.dart:236-275` (the strip cell)
- Test: `test/widgets/inputs/segmented_toggle_test.dart`

**Interfaces:**
- Consumes: `AppColors.primaryContainer`, `lavender`.

- [ ] **Step 1: Write the failing test**

Append to `test/widgets/inputs/segmented_toggle_test.dart` (add `import 'package:expense_tracker/theme/app_colors.dart';` if missing):

```dart
  BoxDecoration thumb(WidgetTester tester) => tester
      .widget<AnimatedContainer>(find.descendant(
          of: find.byType(SegmentedToggle<int>),
          matching: find.byType(AnimatedContainer)))
      .decoration! as BoxDecoration;

  testWidgets('filled toggle selects with the brand tint, not a gradient',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SegmentedToggle<int>(
          filled: true,
          options: const [SegmentOption(0, 'All'), SegmentOption(1, 'Income')],
          value: 0,
          onChanged: (_) {},
        ),
      ),
    ));
    final c = AppColors.light();
    expect(thumb(tester).gradient, isNull);
    expect(thumb(tester).color, c.primaryContainer);
    expect(tester.widget<Text>(find.text('All')).style!.color, c.lavender);
  });

  testWidgets('a tinted toggle keeps its own tint', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SegmentedToggle<int>(
          options: const [
            SegmentOption(0, 'Expense', iconColor: Color(0xFFB93A43)),
            SegmentOption(1, 'Income', iconColor: Color(0xFF13775C)),
          ],
          value: 0,
          onChanged: (_) {},
        ),
      ),
    ));
    expect(thumb(tester).border, isNotNull);
    expect(tester.widget<Text>(find.text('Expense')).style!.color,
        const Color(0xFFB93A43));
  });
```

- [ ] **Step 2: Run them and watch them fail**

Run: `flutter test test/widgets/inputs/segmented_toggle_test.dart`
Expected: the first test FAILS (gradient is `pillGradient`, label is white). The second PASSES already and guards the tinted path.

- [ ] **Step 3: Implement the toggle**

`lib/widgets/inputs/segmented_toggle.dart`, thumb `BoxDecoration`: delete `gradient: filled ? colors.pillGradient : null,` and change the `color:` expression's first branch:

```dart
                  color: filled
                      ? colors.primaryContainer
                      : tint == null
```

Label colour (~line 144): replace `? Colors.white` with `? colors.lavender`. Update the `filled` doc comment to "Brand-tint thumb (`primaryContainer`) with lavender text (Activity's All / Income / Expenses)."

- [ ] **Step 4: Implement the nav pill**

`lib/widgets/glass_bottom_nav.dart`, `_Pill` `BoxDecoration`:

```dart
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(23),
            ),
```

This drops `gradient: colors.pillGradient` and the purple `boxShadow`. In the sweep `LinearGradient`, lower the middle stop from `Colors.white.withValues(alpha: 0.40)` to `colors.lavender.withValues(alpha: 0.18)`, because a white sweep is invisible on the light container. In `_Tab.build`: `final ink = Color.lerp(colors.textSecondary, colors.lavender, reveal)!;`, and in the label `TextStyle` replace `color: Colors.white` with `color: colors.lavender`. Update the class doc's "expands into a gradient pill" to "expands into a brand-tint pill". The glow under the active slot (~line 196, `BoxShadow(color: colors.primary.withValues(alpha: 0.55), blurRadius: 36)`) becomes `colors.primary.withValues(alpha: colors.isDark ? 0.18 : 0.10)`, a faint tint rather than a purple bloom.

- [ ] **Step 5: Implement the category strip cell**

`lib/widgets/inputs/category_selector.dart`, strip `AnimatedContainer` decoration: replace the `color:` / `gradient:` pair with

```dart
                    color: active && logoAsset == null
                        ? colors.primaryContainer
                        : colors.surfaceVariant,
```

Delete the `gradient:` line. Change the `border:` ternary so that an active non-logo cell also gets the ring:

```dart
                    border: dashed
                        ? Border.all(color: colors.border, width: 1.5)
                        : active
                            ? Border.all(color: colors.lavender, width: 2)
                            : null,
```

Delete the `boxShadow:` glow. In the fallback `Icon`, replace `? Colors.white` with `? colors.lavender`. Update the class doc's "The selected one fills with the brand gradient and lifts on a purple glow" to "The selected one takes the brand tint and a lavender ring".

- [ ] **Step 6: Run and pass**

Run: `flutter test test/widgets/inputs/ test/widgets/`
Expected: PASS.

- [ ] **Step 7: Commit (only if the user asked)**

```bash
git add lib/widgets/inputs/segmented_toggle.dart lib/widgets/glass_bottom_nav.dart lib/widgets/inputs/category_selector.dart test/widgets/inputs/segmented_toggle_test.dart
git commit -m "feat(ui): selected states use the brand tint instead of a gradient fill"
```

---

### Task 5: Balance card on the lavender wash

**Files:**
- Modify: `lib/widgets/money/balance_hero_card.dart` (whole file: `BalanceHeroCard`, `_TrendChip`, `_EndTag`, `_Axis`, `_PeriodDropdown`)
- Test: `test/widgets/money/balance_hero_card_test.dart`

**Interfaces:**
- Consumes: `AppColors.washGradient`, `textPrimary`, `lavender`, `primary`, `onPrimary`, `income`, `expense`, `border` (Task 1).

- [ ] **Step 1: Write the failing test**

Append to `test/widgets/money/balance_hero_card_test.dart`, and add `import 'package:expense_tracker/theme/app_colors.dart';`:

```dart
  for (final hidden in [false, true]) {
    testWidgets('light card sits on the wash with no white text '
        '(hidden: $hidden)', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: BalanceHeroCard(
            balance: 1250.5,
            series: const [800, 900, 1100, 1250.5],
            period: BalancePeriod.month,
            onPeriodChanged: (_) {},
            changePercent: 8.4,
            currencySymbol: '\$',
            hidden: hidden,
            onToggleHidden: () {},
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final card = tester
          .widgetList<Container>(find.descendant(
              of: find.byType(BalanceHeroCard),
              matching: find.byType(Container)))
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .first;
      expect(card.gradient, AppColors.light().washGradient);
      // The selected axis tag keeps white on solid purple; any other white
      // text would vanish on the light wash.
      final whites = tester
          .widgetList<Text>(find.descendant(
              of: find.byType(BalanceHeroCard), matching: find.byType(Text)))
          .where((t) => t.style?.color == Colors.white)
          .map((t) => t.data)
          .toList();
      expect(whites.length, lessThanOrEqualTo(1), reason: '$whites');
    });
  }
```

- [ ] **Step 2: Run it and watch it fail**

Run: `flutter test test/widgets/money/balance_hero_card_test.dart`
Expected: FAIL. `card.gradient` is `heroGradient`, and the card contains several white texts.

- [ ] **Step 3: Implement**

In `lib/widgets/money/balance_hero_card.dart`:

1. Delete `static const _up = Color(0xFF6EE7B7);` and `static const _down = Color(0xFFFDA4AF);`. In `_TrendChip.build`, add `final colors = context.colors;` and use `final tone = up ? colors.income : colors.expense;`.
2. In every `build` method in the file that uses `Colors.white`, add `final ink = context.colors.textPrimary;` (or `colors.textPrimary` where `colors` already exists), then replace every `Colors.white` with `ink`, keeping each `.withValues(alpha: …)` as it is.
3. **Exception, `_Axis`:** the last tick's tag background `const Color(0xFF7C3AED)` becomes `context.colors.primary`, and *its* text stays white. Write that label's colour as `i == labels.length - 1 ? Colors.white : ink.withValues(alpha: 0.75)`.
4. Card `BoxDecoration`: `gradient: colors.washGradient,`, `boxShadow: AppShadows.card(colors),`, and add `border: Border.all(color: colors.border),`.
5. Sparkline:

```dart
                      lineGradient: [colors.primary, colors.lavender],
                      fillColor: colors.lavender.withValues(alpha: 0.28),
                      dotColor: colors.lavender,
                      dotRingColor: colors.lavender.withValues(alpha: 0.3),
                      gridLines: ticks.length,
                      gridColor: ink.withValues(alpha: 0.08),
```

6. Sheen (the white radial bloom at the top right): change its colours to `colors.primary.withValues(alpha: colors.isDark ? 0.18 : 0.08)` → `colors.primary.withValues(alpha: 0)`, so it reads as a soft brand glow on the wash.
7. Update the class doc comment so it describes the lavender wash with dark ink instead of the purple gradient.

- [ ] **Step 4: Run and pass**

Run: `flutter test test/widgets/money/ test/screens/screen_layout_test.dart`
Expected: PASS, including the 2x text-scale layout tests for Home.

- [ ] **Step 5: Commit (only if the user asked)**

```bash
git add lib/widgets/money/balance_hero_card.dart test/widgets/money/balance_hero_card_test.dart
git commit -m "feat(home): balance card on the lavender wash with dark ink"
```

---

### Task 6: Neutralise decorative purple and decorative money colours

**Files:**
- Modify: `lib/widgets/feedback/quick_action_button.dart` (add `filled`; default tone)
- Modify: `lib/screens/home_dashboard.dart:382-420` (quick-action list)
- Modify: `lib/screens/profile.dart` (`_row` default tone ~line 1055; `_Item` tones for Savings goals, Debts & loans, App lock, Lock after, Currency)
- Modify: `lib/widgets/tag_input_field.dart:70-90`
- Modify: `lib/widgets/feedback/empty_state.dart:136-148,198-208`
- Test: `test/widgets/feedback/quick_action_button_test.dart` (create)

**Interfaces:**
- Consumes: `AppColors.primary`, `onPrimary`, `textPrimary`, `surfaceVariant`, `primaryContainer`, `lavender`, `categoryTone`.
- Produces: `QuickActionButton({..., bool filled = false})`.

- [ ] **Step 1: Write the failing test**

Create `test/widgets/feedback/quick_action_button_test.dart`:

```dart
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/quick_action_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget button) =>
      tester.pumpWidget(MaterialApp(
          theme: AppTheme.light, home: Scaffold(body: Center(child: button))));

  Color tileFill(WidgetTester tester) => (tester
          .widgetList<Container>(find.descendant(
              of: find.byType(QuickActionButton),
              matching: find.byType(Container)))
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .first)
      .color!;

  testWidgets('the filled action is solid brand purple with a white glyph',
      (tester) async {
    await pump(
        tester,
        QuickActionButton(
            icon: Symbols.remove_rounded,
            label: 'Expense',
            filled: true,
            onTap: () {}));
    final c = AppColors.light();
    expect(tileFill(tester), c.primary);
    expect(tester.widget<Icon>(find.byIcon(Symbols.remove_rounded)).color,
        c.onPrimary);
  });

  testWidgets('an action with no tone is neutral, not purple', (tester) async {
    await pump(
        tester,
        QuickActionButton(
            icon: Symbols.adjust_rounded, label: 'Budget', onTap: () {}));
    expect(tester.widget<Icon>(find.byIcon(Symbols.adjust_rounded)).color,
        AppColors.light().textPrimary);
  });
}
```

- [ ] **Step 2: Run it and watch it fail**

Run: `flutter test test/widgets/feedback/quick_action_button_test.dart`
Expected: FAIL to compile, because there is no `filled` parameter.

- [ ] **Step 3: Implement `QuickActionButton`**

Add `this.filled = false,` to the constructor and the field:

```dart
  /// The one primary action in a row (Add Expense): solid brand purple with
  /// a white glyph. Everything else is a soft tint of its tone.
  final bool filled;
```

In `build`: `final tone = widget.tone ?? colors.textPrimary;`. Then in the tile `BoxDecoration`:

```dart
                color: widget.filled
                    ? colors.primary
                    : tone.withValues(alpha: colors.isDark ? 0.13 : 0.11),
```

And the icon: `color: widget.filled ? colors.onPrimary : tone`.

- [ ] **Step 4: Update Home's quick actions**

In `lib/screens/home_dashboard.dart`, change the record list so that it carries `filled`, and pass it through. The loop header becomes `for (final (icon, label, tone, filled, onTap) in [`, and each record becomes:

```dart
                                  (
                                    Symbols.add_rounded,
                                    'Income',
                                    colors.income,
                                    false,
                                    () => Navigator.pushNamed(
                                        context, '/add_income'),
                                  ),
                                  (
                                    Symbols.remove_rounded,
                                    'Expense',
                                    null,
                                    true,
                                    () => Navigator.pushNamed(
                                        context, '/add_expense'),
                                  ),
                                  (
                                    Symbols.adjust_rounded,
                                    'Budget',
                                    null,
                                    false,
                                    () => Navigator.pushNamed(
                                        context, '/budget_settings'),
                                  ),
                                  (
                                    Symbols.sync_alt_rounded,
                                    'Recurring',
                                    null,
                                    false,
                                    () => Navigator.pushNamed(
                                        context, '/recurring_transactions'),
                                  ),
                                  (
                                    Symbols.more_horiz_rounded,
                                    'More',
                                    null,
                                    false,
                                    () => _showMore(context),
                                  ),
```

The record type's `tone` is now `Color?`. In the `QuickActionButton(...)` call, add `filled: filled,`. Delete the "amber-600 on paper" comment that went with the old Recurring tone.

- [ ] **Step 5: Profile row tones**

In `lib/screens/profile.dart` `_row`: `final tone = item.destructive ? colors.danger : (item.tone ?? colors.textPrimary);`. Then, inside `_build`, before `final groups = …`, add:

```dart
    // Red and green only mean money, so rows that used them as decoration
    // take category-pool tones instead.
    final rose = colors.categoryTone(const Color(0xFFFB7185));
    final teal = colors.categoryTone(const Color(0xFF2DD4BF));
```

Replace `tone: colors.expense` with `tone: rose` on the Savings goals, App lock and Lock after items. Replace `tone: colors.income` with `tone: teal` on the Debts & loans and Currency items. `colors.info` and `amber` stay.

- [ ] **Step 6: Tag chips and empty state**

`lib/widgets/tag_input_field.dart` (~lines 70-90): change the chip fill `colors.primary.withValues(alpha: 0.22)` to `colors.surfaceVariant`, and both `colors.lavender` inks (label and remove icon) to `colors.textSecondary`.

`lib/widgets/feedback/empty_state.dart`:
- Halo (~142-144): replace `colors.primary` with `colors.textPrimary` in both stops, and lower the inner alpha to `colors.isDark ? 0.10 : 0.05`.
- Badge (~203-207): replace `gradient: colors.pillGradient,` and the glow with `color: colors.primaryContainer,`, and its icon colour `Colors.white` with `colors.lavender`.

Leave these as they are; they already follow the spec. Their purple shows only in a focused or selected state:
- `app_text_field.dart`, `search_field.dart`: focus glow plus a `lavender` cursor and icon.
- `date_field.dart`, `filter_chip_row.dart`, `active_filter_banner.dart`: selected or active state, `primary` at about 26% plus `lavender` ink.
- `app_top_bar.dart:171`: the `lavender` link text.

- [ ] **Step 7: Run and pass**

Run: `flutter test test/widgets/ test/screens/`
Expected: PASS.

- [ ] **Step 8: Commit (only if the user asked)**

```bash
git add lib/widgets/feedback/quick_action_button.dart lib/screens/home_dashboard.dart lib/screens/profile.dart lib/widgets/tag_input_field.dart lib/widgets/feedback/empty_state.dart test/widgets/feedback/quick_action_button_test.dart
git commit -m "feat(ui): neutral surfaces; Add Expense is the one filled action"
```

---

### Task 7: Docs and visual check

**Files:**
- Modify: `CLAUDE.md` (Design System section)
- Temporary: `test/tmp_shot/shot_test.dart` (deleted at the end)

- [ ] **Step 1: Update CLAUDE.md's colour rules**

In the "Rules worth knowing before touching colour" list:
- Replace the `primary` bullet's "(#6C43A8) is a **fill**: gradients, bars, pills, rings, the FAB." with "(#7046B8) is a **fill**: solid on the primary button, FAB and Add Expense quick action; `primaryContainer` + `lavender` is the active/selected treatment (nav pill, filled toggle, category strip)."
- Replace the "One brand gradient per screen …" bullet with: "No brand gradient on controls. The balance card uses `washGradient` (surface → lavender tint) with dark ink; goal rings and avatar initials keep `pillGradient`; the splash and the profile aurora are brand moments. About 90% of the interface is neutral."
- Replace "Green and red only mean money moved or a budget was broken … Expense amounts are foreground-coloured with a "−", not red." with: "Green and red only mean money. Expenses are soft red (`expense`, #B93A43 / #FF8A8F) with "−", income green with "+", transfers neutral. Over budget is `danger` (#D40008 / #FF6467) plus an icon and a word. A money colour is never decoration: Profile rows use rose / teal from the category pool instead."

- [ ] **Step 2: Run analyze and the full suite**

Run: `flutter analyze` then `flutter test`
Expected: "No issues found!" and "All tests passed!".

- [ ] **Step 3: Visual check**

Create `test/tmp_shot/shot_test.dart` by copying the header, `_providers` and `_host` from `test/screens/screen_layout_test.dart`, with this `main`:

```dart
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    setupFirebaseCoreMocks();
    SharedPreferences.setMockInitialValues({});
    await Firebase.initializeApp();
  });
  for (final (name, theme) in [('light', AppTheme.light), ('dark', AppTheme.dark)]) {
    for (final (screen, widget) in [
      ('home', const HomeDashboard()),
      ('activity', const TransactionsHistoryScreen()),
      ('profile', const ProfileScreen()),
    ]) {
      testWidgets('shot $screen $name', (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        await tester.pumpWidget(_host(widget, theme, 1.0));
        await tester.pump(const Duration(milliseconds: 900));
        await expectLater(find.byWidget(widget), matchesGoldenFile('${screen}_$name.png'));
      });
    }
  }
}
```

Run: `flutter test test/tmp_shot/shot_test.dart --update-goldens`, then open each PNG. Check that purple appears only on the active nav tab, the Add Expense tile, the balance chart and wash, the selected toggle, and buttons; that cards and tiles are neutral; and that no text is invisible on the light balance card.

- [ ] **Step 4: Remove the temporary test**

Run: `rm -rf test/tmp_shot`

- [ ] **Step 5: Commit (only if the user asked)**

```bash
git add CLAUDE.md
git commit -m "docs: purple-as-accent colour rules"
```
