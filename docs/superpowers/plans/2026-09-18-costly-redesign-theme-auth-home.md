# Costly Redesign — Theme Core + Auth + Home Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stand up the design-system theme core (colors, typography, spacing) and only the shared widgets that Splash, Login, Register, and Home Dashboard actually consume, then redesign those four screens to use them — a real, visible, end-to-end slice of the redesign, not speculative infrastructure.

**Architecture:** `lib/theme/` holds tokens as a `ThemeExtension<AppColors>` plus plain style/spacing classes, registered on `ThemeData` via `AppTheme.light` / `AppTheme.dark` and wired into `MaterialApp` in `lib/main.dart`. `lib/widgets/{money,progress,feedback,layout,navigation,inputs}/` hold small, stateless, presentation-only widgets with no provider coupling — screens keep owning all Firebase/Provider logic and just pass data in. Every widget/screen reads colors via `Theme.of(context).extension<AppColors>()!`, never a hardcoded hex.

**Tech Stack:** Flutter, `provider`, `google_fonts` (new), `phosphor_flutter` (new), existing Firebase/Firestore providers (untouched).

**Spec:** `docs/design/costly-redesign-prompt.md` (sections 3–9 for tokens/components; §19 for phasing — this plan implements the first slice of Phase B, scoped down from "all widgets" to "only what these 4 screens need," per lean-incremental decision).

**Scope note (why this is smaller than §19 Phase A+B):** the original phasing spec called for building all ~40 shared widgets before any screen. That's speculative — CircularProgressRing, charts, AmountInput, CategorySelector, tags, dialogs, profile widgets etc. have no consumer yet. This plan builds exactly what Splash/Login/Register/Home need; remaining widgets get built in the plan for the screen phase that first needs them.

## Global Constraints

* Font: Plus Jakarta Sans via `google_fonts`. Money amounts use tabular figures (`FontFeature.tabularFigures()`).
* Brand colors (light): primary `#5D3891`, primaryContainer `#EDE6F7`, accent `#F99417`. Dark: primary `#9B7BD1`, primaryContainer `#2E2340`, accent `#FFA940`. Full token table: spec §4.
* Radius: sm 10, md 16, lg 24, xl 28, full pill. Spacing grid: 4/8/12/16/20/24/32/40. Card shadow (light only) `0 4 16 rgba(30,27,38,0.06)`; dark mode uses tonal surfaces, no shadows.
* Minimum touch target 48×48dp.
* Income is always green (`#16A34A` light / `#4ADE80` dark), expense always red/coral (`#E5484D` / `#FF6B6F`). Never swap. Always pair color with `+`/`−` sign.
* No hardcoded hex colors inside widget or screen files — read from `Theme.of(context).extension<AppColors>()!`. (`app_colors.dart` itself is the one file allowed to define the hex literals.)
* Existing provider/service logic (Firebase Auth, Firestore fetches, SharedPreferences remember-me, recurring-transaction processing) must be preserved exactly — this is a visual redesign only, per project CLAUDE.md and the design spec's "keep every feature, field, and flow" rule.
* Package name for imports: `expense_tracker` (see `pubspec.yaml`).

---

## File Structure

```
lib/theme/
  app_spacing.dart      // AppSpacing, AppRadius, AppShadows
  app_colors.dart        // AppColors ThemeExtension (light/dark)
  app_typography.dart    // AppTypography styles, MoneySize enum
  app_theme.dart          // AppTheme.light / AppTheme.dark ThemeData

lib/widgets/money/
  money_text.dart         // MoneyText, MoneyType, AppMoneyFormat.compact
  category_icon.dart      // CategoryIcon
  transaction_tile.dart   // TransactionTile
  stat_card.dart          // StatCard
  balance_hero_card.dart  // BalanceHeroCard

lib/widgets/progress/
  progress_bar_with_label.dart   // ProgressBarWithLabel

lib/widgets/feedback/
  app_button.dart          // AppButton, AppButtonVariant, AppButtonSize
  empty_state.dart          // EmptyState
  skeleton_loader.dart      // SkeletonBox, SkeletonListTile, SkeletonCard

lib/widgets/layout/
  app_scaffold.dart   // AppScaffold
  app_top_bar.dart     // AppTopBar (large / standard variants)
  section_header.dart  // SectionHeader

lib/widgets/navigation/
  floating_nav_bar.dart   // FloatingNavBar (redesigned in place, same public API)

lib/widgets/inputs/
  app_text_field.dart   // AppTextField

lib/screens/
  splash_screen.dart     // redesigned
  login_screen.dart       // redesigned
  register_screen.dart    // redesigned
  home_dashboard.dart      // redesigned

lib/main.dart   // theme:/darkTheme: wired to AppTheme.light/dark
pubspec.yaml    // + google_fonts, phosphor_flutter
```

---

## Task 1: Add theme dependencies

**Files:**
- Modify: `pubspec.yaml`

- [ ] **Step 1: Add dependencies**

Add under `dependencies:` in `pubspec.yaml` (after `flutter_local_notifications`/`timezone`):

```yaml
  google_fonts: ^6.2.1
  phosphor_flutter: ^2.1.0
```

- [ ] **Step 2: Fetch packages**

Run: `flutter pub get`
Expected: resolves cleanly. If a version conflict is reported, bump the offending package to the version pub suggests in the error and re-run.

- [ ] **Step 3: Commit**

```bash
git add pubspec.yaml pubspec.lock
git commit -m "chore: add google_fonts and phosphor_flutter for redesign"
```

---

## Task 2: Spacing, radius, and shadow tokens

**Files:**
- Create: `lib/theme/app_spacing.dart`
- Test: `test/theme/app_spacing_test.dart`

**Interfaces:**
- Produces: `AppSpacing` (static doubles `xs=4, sm=8, md=12, lg=16, xl=20, xxl=24, xxxl=32, huge=40`), `AppRadius` (static doubles `sm=10, md=16, lg=24, xl=28, full=999`), `AppShadows.card(Brightness)` and `AppShadows.floating(Brightness)` returning `List<BoxShadow>` (empty list in dark mode).

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_spacing.dart';

void main() {
  test('spacing steps follow the 4pt grid', () {
    expect(AppSpacing.md, 12);
    expect(AppRadius.lg, 24);
  });

  test('dark mode has no card shadow, light mode does', () {
    expect(AppShadows.card(Brightness.dark), isEmpty);
    expect(AppShadows.card(Brightness.light), isNotEmpty);
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/theme/app_spacing_test.dart`
Expected: FAIL — `app_spacing.dart` not found.

- [ ] **Step 3: Implement**

```dart
import 'package:flutter/material.dart';

class AppSpacing {
  AppSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;
}

class AppRadius {
  AppRadius._();
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 28;
  static const double full = 999;
}

class AppShadows {
  AppShadows._();

  static List<BoxShadow> card(Brightness brightness) {
    if (brightness == Brightness.dark) return const [];
    return [
      BoxShadow(
        color: const Color(0xFF1E1B26).withValues(alpha: 0.06),
        blurRadius: 16,
        offset: const Offset(0, 4),
      ),
    ];
  }

  static List<BoxShadow> floating(Brightness brightness) {
    if (brightness == Brightness.dark) return const [];
    return [
      BoxShadow(
        color: const Color(0xFF1E1B26).withValues(alpha: 0.12),
        blurRadius: 24,
        offset: const Offset(0, 8),
      ),
    ];
  }
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/theme/app_spacing_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/theme/app_spacing.dart test/theme/app_spacing_test.dart
git commit -m "feat: add spacing, radius, and shadow tokens"
```

---

## Task 3: AppColors theme extension

**Files:**
- Create: `lib/theme/app_colors.dart`
- Test: `test/theme/app_colors_test.dart`

**Interfaces:**
- Consumes: nothing.
- Produces: `AppColors extends ThemeExtension<AppColors>` with fields `primary, primaryContainer, onPrimary, accent, accentContainer, income, expense, warning, danger, info, success, background, surface, surfaceVariant, border, textPrimary, textSecondary, textDisabled` (all `Color`), plus `categoryPalette` and `brandGradient` (`List<Color>`). Factories `AppColors.light()` / `AppColors.dark()`. Extension getter `context.colors` (via `BuildContext` extension `AppColorsX`) as sugar for `Theme.of(context).extension<AppColors>()!`.

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';

void main() {
  test('light tokens match spec', () {
    final c = AppColors.light();
    expect(c.primary, const Color(0xFF5D3891));
    expect(c.income, const Color(0xFF16A34A));
    expect(c.expense, const Color(0xFFE5484D));
    expect(c.categoryPalette.length, 10);
  });

  test('dark tokens match spec', () {
    final c = AppColors.dark();
    expect(c.primary, const Color(0xFF9B7BD1));
    expect(c.background, const Color(0xFF0F0D14));
  });

  test('lerp interpolates between light and dark', () {
    final l = AppColors.light();
    final d = AppColors.dark();
    final mid = l.lerp(d, 0.5) as AppColors;
    expect(mid.primary, Color.lerp(l.primary, d.primary, 0.5));
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/theme/app_colors_test.dart`
Expected: FAIL — file not found.

- [ ] **Step 3: Implement**

```dart
import 'package:flutter/material.dart';

class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.primary,
    required this.primaryContainer,
    required this.onPrimary,
    required this.accent,
    required this.accentContainer,
    required this.income,
    required this.expense,
    required this.warning,
    required this.danger,
    required this.info,
    required this.success,
    required this.background,
    required this.surface,
    required this.surfaceVariant,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDisabled,
    required this.categoryPalette,
    required this.brandGradient,
  });

  final Color primary;
  final Color primaryContainer;
  final Color onPrimary;
  final Color accent;
  final Color accentContainer;
  final Color income;
  final Color expense;
  final Color warning;
  final Color danger;
  final Color info;
  final Color success;
  final Color background;
  final Color surface;
  final Color surfaceVariant;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textDisabled;
  final List<Color> categoryPalette;
  final List<Color> brandGradient;

  static const List<Color> _categoryPalette = [
    Color(0xFF7B52AB), Color(0xFFF99417), Color(0xFF3B82F6), Color(0xFF14B8A6),
    Color(0xFFEC4899), Color(0xFF84CC16), Color(0xFFF43F5E), Color(0xFF8B5CF6),
    Color(0xFF0EA5E9), Color(0xFFEAB308),
  ];

  factory AppColors.light() => const AppColors(
        primary: Color(0xFF5D3891),
        primaryContainer: Color(0xFFEDE6F7),
        onPrimary: Color(0xFFFFFFFF),
        accent: Color(0xFFF99417),
        accentContainer: Color(0xFFFFF1DE),
        income: Color(0xFF16A34A),
        expense: Color(0xFFE5484D),
        warning: Color(0xFFF59E0B),
        danger: Color(0xFFDC2626),
        info: Color(0xFF3B82F6),
        success: Color(0xFF16A34A),
        background: Color(0xFFF7F6FB),
        surface: Color(0xFFFFFFFF),
        surfaceVariant: Color(0xFFF1EEF6),
        border: Color(0xFFE7E3EF),
        textPrimary: Color(0xFF1E1B26),
        textSecondary: Color(0xFF6B6577),
        textDisabled: Color(0xFFB3ADBF),
        categoryPalette: _categoryPalette,
        brandGradient: [Color(0xFF5D3891), Color(0xFF7B52AB), Color(0xFF9B6BD6)],
      );

  // Dark gradient has no explicit hex in the spec ("slightly deeper"); derived
  // from the dark primaryContainer/primary so it stays inside the dark palette.
  factory AppColors.dark() => const AppColors(
        primary: Color(0xFF9B7BD1),
        primaryContainer: Color(0xFF2E2340),
        onPrimary: Color(0xFF140E1F),
        accent: Color(0xFFFFA940),
        accentContainer: Color(0xFF3A2A14),
        income: Color(0xFF4ADE80),
        expense: Color(0xFFFF6B6F),
        warning: Color(0xFFFBBF24),
        danger: Color(0xFFF87171),
        info: Color(0xFF60A5FA),
        success: Color(0xFF4ADE80),
        background: Color(0xFF0F0D14),
        surface: Color(0xFF1A1722),
        surfaceVariant: Color(0xFF24202E),
        border: Color(0xFF2E2A38),
        textPrimary: Color(0xFFF4F2F8),
        textSecondary: Color(0xFFA39DB0),
        textDisabled: Color(0xFF5E5869),
        categoryPalette: _categoryPalette,
        brandGradient: [Color(0xFF2E2340), Color(0xFF3F2E5C), Color(0xFF5D3891)],
      );

  @override
  AppColors copyWith({
    Color? primary,
    Color? primaryContainer,
    Color? onPrimary,
    Color? accent,
    Color? accentContainer,
    Color? income,
    Color? expense,
    Color? warning,
    Color? danger,
    Color? info,
    Color? success,
    Color? background,
    Color? surface,
    Color? surfaceVariant,
    Color? border,
    Color? textPrimary,
    Color? textSecondary,
    Color? textDisabled,
    List<Color>? categoryPalette,
    List<Color>? brandGradient,
  }) {
    return AppColors(
      primary: primary ?? this.primary,
      primaryContainer: primaryContainer ?? this.primaryContainer,
      onPrimary: onPrimary ?? this.onPrimary,
      accent: accent ?? this.accent,
      accentContainer: accentContainer ?? this.accentContainer,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      success: success ?? this.success,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceVariant: surfaceVariant ?? this.surfaceVariant,
      border: border ?? this.border,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textDisabled: textDisabled ?? this.textDisabled,
      categoryPalette: categoryPalette ?? this.categoryPalette,
      brandGradient: brandGradient ?? this.brandGradient,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      primary: c(primary, other.primary),
      primaryContainer: c(primaryContainer, other.primaryContainer),
      onPrimary: c(onPrimary, other.onPrimary),
      accent: c(accent, other.accent),
      accentContainer: c(accentContainer, other.accentContainer),
      income: c(income, other.income),
      expense: c(expense, other.expense),
      warning: c(warning, other.warning),
      danger: c(danger, other.danger),
      info: c(info, other.info),
      success: c(success, other.success),
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceVariant: c(surfaceVariant, other.surfaceVariant),
      border: c(border, other.border),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textDisabled: c(textDisabled, other.textDisabled),
      categoryPalette: t < 0.5 ? categoryPalette : other.categoryPalette,
      brandGradient: t < 0.5 ? brandGradient : other.brandGradient,
    );
  }
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/theme/app_colors_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/theme/app_colors.dart test/theme/app_colors_test.dart
git commit -m "feat: add AppColors theme extension for light and dark tokens"
```

---

## Task 4: Typography and ThemeData assembly (wires into main.dart)

**Files:**
- Create: `lib/theme/app_typography.dart`
- Create: `lib/theme/app_theme.dart`
- Modify: `lib/main.dart:166-182` (the `theme:`/`darkTheme:` blocks)
- Test: `test/theme/app_theme_test.dart`

**Interfaces:**
- Consumes: `AppColors` (Task 3), `AppSpacing`/`AppShadows` unused here but available.
- Produces: `MoneySize` enum (`display, headline, title, body`), `AppTypography` static `TextStyle` getters (`displayMoney, headlineMoney, titleLarge, titleMedium, bodyLarge, bodyMedium, labelMedium, labelSmall`) and `AppTypography.moneyStyle(MoneySize)` (always tabular figures), `AppTypography.textTheme(Brightness)`. `AppTheme.light` / `AppTheme.dark` static `ThemeData` getters with `extensions: [AppColors.light()/dark()]` registered.

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/theme/app_typography.dart';

void main() {
  test('AppTheme registers AppColors extension', () {
    final light = AppTheme.light.extension<AppColors>();
    final dark = AppTheme.dark.extension<AppColors>();
    expect(light!.primary, const Color(0xFF5D3891));
    expect(dark!.primary, const Color(0xFF9B7BD1));
  });

  test('money styles carry tabular figures', () {
    final style = AppTypography.moneyStyle(MoneySize.display);
    expect(style.fontSize, 40);
    expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/theme/app_theme_test.dart`
Expected: FAIL — files not found.

- [ ] **Step 3: Implement `lib/theme/app_typography.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum MoneySize { display, headline, title, body }

class AppTypography {
  AppTypography._();

  static TextStyle get _base => GoogleFonts.plusJakartaSans();

  static TextStyle get displayMoney => _base.copyWith(
      fontSize: 40, fontWeight: FontWeight.w700, height: 1.1);
  static TextStyle get headlineMoney => _base.copyWith(
      fontSize: 28, fontWeight: FontWeight.w700, height: 1.15);
  static TextStyle get titleLarge =>
      _base.copyWith(fontSize: 22, fontWeight: FontWeight.w700);
  static TextStyle get titleMedium =>
      _base.copyWith(fontSize: 17, fontWeight: FontWeight.w600);
  static TextStyle get bodyLarge =>
      _base.copyWith(fontSize: 16, fontWeight: FontWeight.w500);
  static TextStyle get bodyMedium =>
      _base.copyWith(fontSize: 14, fontWeight: FontWeight.w400);
  static TextStyle get labelMedium =>
      _base.copyWith(fontSize: 13, fontWeight: FontWeight.w600);
  static TextStyle get labelSmall => _base.copyWith(
      fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8);

  static TextStyle moneyStyle(MoneySize size) {
    final style = switch (size) {
      MoneySize.display => displayMoney,
      MoneySize.headline => headlineMoney,
      MoneySize.title => titleLarge,
      MoneySize.body => bodyLarge.copyWith(fontWeight: FontWeight.w600),
    };
    return style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  }

  static TextTheme textTheme(Brightness brightness) {
    final color = brightness == Brightness.dark
        ? const Color(0xFFF4F2F8)
        : const Color(0xFF1E1B26);
    return GoogleFonts.plusJakartaSansTextTheme()
        .apply(bodyColor: color, displayColor: color);
  }
}
```

- [ ] **Step 4: Implement `lib/theme/app_theme.dart`**

```dart
import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_typography.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(AppColors.light(), Brightness.light);
  static ThemeData get dark => _build(AppColors.dark(), Brightness.dark);

  static ThemeData _build(AppColors colors, Brightness brightness) {
    return ThemeData(
      brightness: brightness,
      useMaterial3: true,
      scaffoldBackgroundColor: colors.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: colors.primary,
        brightness: brightness,
      ).copyWith(primary: colors.primary, surface: colors.surface),
      textTheme: AppTypography.textTheme(brightness),
      extensions: [colors],
    );
  }
}
```

- [ ] **Step 5: Wire into `lib/main.dart`**

Replace the current inline `theme:`/`darkTheme:` (around `lib/main.dart:166-182`):

```dart
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF5D3891),
              brightness: Brightness.light,
            ),
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFFF5F5F5),
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF7B52AB),
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
            scaffoldBackgroundColor: const Color(0xFF121212),
            cardColor: const Color(0xFF1E1E1E),
          ),
```

with:

```dart
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
```

Add the import at the top of `lib/main.dart`:

```dart
import 'theme/app_theme.dart';
```

- [ ] **Step 6: Run test, verify it passes**

Run: `flutter test test/theme/app_theme_test.dart && flutter test test/widget_test.dart`
Expected: both PASS (the existing smoke test must still pass unchanged — this confirms the app still boots with the new theme).

- [ ] **Step 7: Commit**

```bash
git add lib/theme/app_typography.dart lib/theme/app_theme.dart lib/main.dart test/theme/app_theme_test.dart
git commit -m "feat: assemble AppTheme and wire it into MaterialApp"
```

---

## Task 5: MoneyText

**Files:**
- Create: `lib/widgets/money/money_text.dart`
- Test: `test/widgets/money/money_text_test.dart`

**Interfaces:**
- Consumes: `context.colors` (Task 3), `AppTypography.moneyStyle` (Task 4).
- Produces: `MoneyType` enum (`income, expense, neutral`), `MoneyText({amount, type, size, showSign, currencySymbol})`, `AppMoneyFormat.compact(double)` (e.g. `12400` → `"12.4K"`, used later by chart widgets).

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';

void main() {
  testWidgets('expense shows minus sign and expense color', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: MoneyText(amount: 42.5, type: MoneyType.expense),
      ),
    ));
    expect(find.text('−\$42.50'), findsOneWidget);
  });

  testWidgets('income shows plus sign', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: MoneyText(amount: 10, type: MoneyType.income, currencySymbol: 'Rs'),
      ),
    ));
    expect(find.text('+Rs10.00'), findsOneWidget);
  });

  test('compact format abbreviates thousands', () {
    expect(AppMoneyFormat.compact(12400), '12.4K');
    expect(AppMoneyFormat.compact(950), '950');
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/widgets/money/money_text_test.dart`
Expected: FAIL — file not found.

- [ ] **Step 3: Implement**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

enum MoneyType { income, expense, neutral }

class MoneyText extends StatelessWidget {
  const MoneyText({
    super.key,
    required this.amount,
    this.type = MoneyType.neutral,
    this.size = MoneySize.body,
    this.showSign = true,
    this.currencySymbol = '\$',
  });

  final double amount;
  final MoneyType type;
  final MoneySize size;
  final bool showSign;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = switch (type) {
      MoneyType.income => colors.income,
      MoneyType.expense => colors.expense,
      MoneyType.neutral => colors.textPrimary,
    };
    final sign = !showSign
        ? ''
        : switch (type) {
            MoneyType.income => '+',
            MoneyType.expense => '−',
            MoneyType.neutral => '',
          };
    final formatted = amount.abs().toStringAsFixed(2);
    return Text(
      '$sign$currencySymbol$formatted',
      style: AppTypography.moneyStyle(size).copyWith(color: color),
    );
  }
}

class AppMoneyFormat {
  AppMoneyFormat._();

  static String compact(double value) {
    final abs = value.abs();
    final sign = value < 0 ? '-' : '';
    if (abs >= 1000000) return '$sign${(abs / 1000000).toStringAsFixed(1)}M';
    if (abs >= 1000) return '$sign${(abs / 1000).toStringAsFixed(1)}K';
    return '$sign${abs.toStringAsFixed(0)}';
  }
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/widgets/money/money_text_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/money/money_text.dart test/widgets/money/money_text_test.dart
git commit -m "feat: add MoneyText widget and compact money formatter"
```

---

## Task 6: CategoryIcon and ProgressBarWithLabel

**Files:**
- Create: `lib/widgets/money/category_icon.dart`
- Create: `lib/widgets/progress/progress_bar_with_label.dart`
- Test: `test/widgets/money/category_icon_test.dart`
- Test: `test/widgets/progress/progress_bar_with_label_test.dart`

**Interfaces:**
- Consumes: `context.colors` (Task 3), `MoneyText`/`AppMoneyFormat` unused directly (progress bar formats its own numbers to keep this task self-contained).
- Produces: `CategoryIcon({icon, color, size = 40})`. `ProgressBarWithLabel({label, spent, limit, currencySymbol})` — color rule: `primary` under 80%, `warning` 80–99%, `danger` at/over 100% (bar stays visually full, caption becomes `"Over by <symbol><amount>"`).

- [ ] **Step 1: Write the failing tests**

```dart
// test/widgets/money/category_icon_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/category_icon.dart';

void main() {
  testWidgets('renders the given icon', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: CategoryIcon(icon: Icons.fastfood, color: Colors.orange),
      ),
    ));
    expect(find.byIcon(Icons.fastfood), findsOneWidget);
  });
}
```

```dart
// test/widgets/progress/progress_bar_with_label_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/progress/progress_bar_with_label.dart';

void main() {
  testWidgets('shows "Over by" caption once spend exceeds the limit', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: ProgressBarWithLabel(label: 'Food', spent: 120, limit: 100),
      ),
    ));
    expect(find.textContaining('Over by'), findsOneWidget);
  });

  testWidgets('shows percentage under the limit', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: ProgressBarWithLabel(label: 'Food', spent: 40, limit: 100),
      ),
    ));
    expect(find.textContaining('40%'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run tests, verify they fail**

Run: `flutter test test/widgets/money/category_icon_test.dart test/widgets/progress/progress_bar_with_label_test.dart`
Expected: FAIL — files not found.

- [ ] **Step 3: Implement `lib/widgets/money/category_icon.dart`**

```dart
import 'package:flutter/material.dart';

class CategoryIcon extends StatelessWidget {
  const CategoryIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 40,
  });

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }
}
```

- [ ] **Step 4: Implement `lib/widgets/progress/progress_bar_with_label.dart`**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class ProgressBarWithLabel extends StatelessWidget {
  const ProgressBarWithLabel({
    super.key,
    required this.label,
    required this.spent,
    required this.limit,
    this.currencySymbol = '\$',
  });

  final String label;
  final double spent;
  final double limit;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final pct = limit <= 0 ? 0.0 : (spent / limit).clamp(0.0, 1.0);
    final rawPct = limit <= 0 ? 0.0 : (spent / limit) * 100;
    final over = spent >= limit;
    final color = over
        ? colors.danger
        : rawPct >= 80
            ? colors.warning
            : colors.primary;
    final caption = over
        ? 'Over by $currencySymbol${(spent - limit).toStringAsFixed(0)}'
        : '${rawPct.toStringAsFixed(0)}% used';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: AppTypography.titleMedium.copyWith(color: colors.textPrimary)),
            Text(caption, style: AppTypography.labelMedium.copyWith(color: color)),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: LinearProgressIndicator(
            value: pct == 0 ? 0.02 : pct,
            minHeight: 8,
            backgroundColor: colors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
```

- [ ] **Step 5: Run tests, verify they pass**

Run: `flutter test test/widgets/money/category_icon_test.dart test/widgets/progress/progress_bar_with_label_test.dart`
Expected: PASS

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/money/category_icon.dart lib/widgets/progress/progress_bar_with_label.dart test/widgets/money/category_icon_test.dart test/widgets/progress/progress_bar_with_label_test.dart
git commit -m "feat: add CategoryIcon and ProgressBarWithLabel widgets"
```

---

## Task 7: StatCard and BalanceHeroCard

**Files:**
- Create: `lib/widgets/money/stat_card.dart`
- Create: `lib/widgets/money/balance_hero_card.dart`
- Test: `test/widgets/money/stat_card_test.dart`
- Test: `test/widgets/money/balance_hero_card_test.dart`

**Interfaces:**
- Consumes: `MoneyText`/`MoneyType` (Task 5), `context.colors` (Task 3).
- Produces: `StatCard({icon, label, amount, type, currencySymbol, trendText, onTap})`. `BalanceHeroCard({balance, income, expense, monthLabel, currencySymbol, onPrevMonth, onNextMonth})` — brand-gradient card with balance `MoneyText.display` + two chips (income ↑ green, expense ↓ red).

- [ ] **Step 1: Write the failing tests**

```dart
// test/widgets/money/stat_card_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:expense_tracker/widgets/money/stat_card.dart';

void main() {
  testWidgets('renders label and amount', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: StatCard(icon: Icons.arrow_downward, label: 'RECEIVED', amount: 500, type: MoneyType.income),
      ),
    ));
    expect(find.text('RECEIVED'), findsOneWidget);
    expect(find.text('+\$500.00'), findsOneWidget);
  });
}
```

```dart
// test/widgets/money/balance_hero_card_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/balance_hero_card.dart';

void main() {
  testWidgets('renders balance, income, and expense', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: BalanceHeroCard(balance: 1250.5, income: 3000, expense: 1749.5),
      ),
    ));
    expect(find.text('\$1250.50'), findsOneWidget);
    expect(find.text('+\$3000.00'), findsOneWidget);
    expect(find.text('−\$1749.50'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run tests, verify they fail**

Run: `flutter test test/widgets/money/stat_card_test.dart test/widgets/money/balance_hero_card_test.dart`
Expected: FAIL — files not found.

- [ ] **Step 3: Implement `lib/widgets/money/stat_card.dart`**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.amount,
    this.type = MoneyType.neutral,
    this.currencySymbol = '\$',
    this.trendText,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final double amount;
  final MoneyType type;
  final String currencySymbol;
  final String? trendText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = type == MoneyType.income
        ? colors.income
        : type == MoneyType.expense
            ? colors.expense
            : colors.primary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppShadows.card(Theme.of(context).brightness),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: accent, size: 14),
                const SizedBox(width: AppSpacing.xs),
                Text(label, style: AppTypography.labelSmall.copyWith(color: accent)),
                const Spacer(),
                if (onTap != null) Icon(Icons.chevron_right, color: accent.withValues(alpha: 0.5), size: 16),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            MoneyText(amount: amount, type: type, size: MoneySize.title, currencySymbol: currencySymbol),
            if (trendText != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(trendText!, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
            ],
          ],
        ),
      ),
    );
  }
}
```

Add `AppShadows` import already covered via `app_colors.dart`? No — add explicit import: `import '../../theme/app_spacing.dart';` (already present above, `AppShadows` lives there too).

- [ ] **Step 4: Implement `lib/widgets/money/balance_hero_card.dart`**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';

class BalanceHeroCard extends StatelessWidget {
  const BalanceHeroCard({
    super.key,
    required this.balance,
    required this.income,
    required this.expense,
    this.monthLabel,
    this.currencySymbol = '\$',
    this.onPrevMonth,
    this.onNextMonth,
  });

  final double balance;
  final double income;
  final double expense;
  final String? monthLabel;
  final String currencySymbol;
  final VoidCallback? onPrevMonth;
  final VoidCallback? onNextMonth;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, AppSpacing.xxl, AppSpacing.xxl, AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors.brandGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: AppShadows.floating(Theme.of(context).brightness),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (onPrevMonth != null)
                IconButton(
                  onPressed: onPrevMonth,
                  icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
                ),
              Expanded(
                child: Text(
                  monthLabel ?? 'Balance this month',
                  textAlign: onPrevMonth != null ? TextAlign.center : TextAlign.start,
                  style: AppTypography.bodyMedium.copyWith(color: Colors.white.withValues(alpha: 0.8)),
                ),
              ),
              if (onNextMonth != null)
                IconButton(
                  onPressed: onNextMonth,
                  icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '$currencySymbol${balance.toStringAsFixed(2)}',
            style: AppTypography.displayMoney.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              _chip(Icons.arrow_upward_rounded, MoneyText(amount: income, type: MoneyType.income, currencySymbol: currencySymbol, size: MoneySize.body)),
              const SizedBox(width: AppSpacing.sm),
              _chip(Icons.arrow_downward_rounded, MoneyText(amount: expense, type: MoneyType.expense, currencySymbol: currencySymbol, size: MoneySize.body)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, Widget money) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 4),
          DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: money),
        ],
      ),
    );
  }
}
```

Note: `MoneyText` sets its own color via `context.colors`; wrapping in `DefaultTextStyle.merge` here is cosmetic only for the icon row and does not override `MoneyText`'s internal color — that's intentional, income/expense colors stay green/red even on the gradient chip per the "never swap income/expense colors" rule (the chip background provides contrast, not a recolor of the text).

- [ ] **Step 5: Run tests, verify they pass**

Run: `flutter test test/widgets/money/stat_card_test.dart test/widgets/money/balance_hero_card_test.dart`
Expected: PASS

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/money/stat_card.dart lib/widgets/money/balance_hero_card.dart test/widgets/money/stat_card_test.dart test/widgets/money/balance_hero_card_test.dart
git commit -m "feat: add StatCard and BalanceHeroCard widgets"
```

---

## Task 8: TransactionTile

**Files:**
- Create: `lib/widgets/money/transaction_tile.dart`
- Test: `test/widgets/money/transaction_tile_test.dart`

**Interfaces:**
- Consumes: `CategoryIcon` (Task 6), `MoneyText`/`MoneyType` (Task 5), `context.colors`.
- Produces: `TransactionTile({title, subtitle, amount, type, icon, iconColor, tags, selected, selectionMode, onTap, onLongPress, onTagTap})` — plain fields, no dependency on `TransactionModel`, so screens map their own data in.

(`DateGroupHeader` is deferred to the Transactions History plan — only that screen groups tiles by date; Home Dashboard shows a flat recent list per spec §10 "04 — Home Dashboard".)

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:expense_tracker/widgets/money/transaction_tile.dart';

void main() {
  testWidgets('shows title, subtitle, and signed amount; tap fires callback', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TransactionTile(
          title: 'Groceries',
          subtitle: 'Food · Today',
          amount: 24.5,
          type: MoneyType.expense,
          icon: Icons.fastfood,
          iconColor: Colors.orange,
          onTap: () => tapped = true,
        ),
      ),
    ));
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Food · Today'), findsOneWidget);
    expect(find.text('−\$24.50'), findsOneWidget);
    await tester.tap(find.byType(TransactionTile));
    expect(tapped, isTrue);
  });

  testWidgets('selection mode shows a checkbox', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TransactionTile(
          title: 'Salary',
          subtitle: 'Income · Today',
          amount: 100,
          type: MoneyType.income,
          icon: Icons.payments,
          iconColor: Colors.green,
          selectionMode: true,
          selected: true,
        ),
      ),
    ));
    expect(find.byType(Checkbox), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/widgets/money/transaction_tile_test.dart`
Expected: FAIL — file not found.

- [ ] **Step 3: Implement `lib/widgets/money/transaction_tile.dart`**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'category_icon.dart';
import 'money_text.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.type,
    required this.icon,
    required this.iconColor,
    this.currencySymbol = '\$',
    this.tags = const [],
    this.selected = false,
    this.selectionMode = false,
    this.onTap,
    this.onLongPress,
    this.onTagTap,
  });

  final String title;
  final String subtitle;
  final double amount;
  final MoneyType type;
  final IconData icon;
  final Color iconColor;
  final String currencySymbol;
  final List<String> tags;
  final bool selected;
  final bool selectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<String>? onTagTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: selected ? colors.primaryContainer : colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          boxShadow: selected ? const [] : AppShadows.card(Theme.of(context).brightness),
        ),
        child: Row(
          children: [
            if (selectionMode) ...[
              Checkbox(value: selected, onChanged: (_) => onTap?.call()),
              const SizedBox(width: AppSpacing.xs),
            ],
            CategoryIcon(icon: icon, color: iconColor),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyLarge.copyWith(color: colors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      children: tags.take(2).map((t) => GestureDetector(
                            onTap: () => onTagTap?.call(t),
                            child: Text('#$t', style: AppTypography.labelMedium.copyWith(color: colors.primary)),
                          )).toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            MoneyText(amount: amount, type: type, size: MoneySize.body, currencySymbol: currencySymbol),
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/widgets/money/transaction_tile_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/money/transaction_tile.dart test/widgets/money/transaction_tile_test.dart
git commit -m "feat: add TransactionTile widget"
```

---

## Task 9: AppButton

**Files:**
- Create: `lib/widgets/feedback/app_button.dart`
- Test: `test/widgets/feedback/app_button_test.dart`

**Interfaces:**
- Consumes: `context.colors` (Task 3), `AppTypography` (Task 4).
- Produces: `AppButtonVariant` (`primary, secondary, outline, text, destructive, google`), `AppButtonSize` (`large=56, medium=48`), `AppButton({label, variant, size, icon, loading, onPressed, expand})`.

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/app_button.dart';

void main() {
  testWidgets('tap fires onPressed', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: AppButton(label: 'Save', onPressed: () => tapped = true)),
    ));
    await tester.tap(find.text('Save'));
    expect(tapped, isTrue);
  });

  testWidgets('loading state shows a spinner and disables tap', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: AppButton(label: 'Save', loading: true, onPressed: () => tapped = true)),
    ));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(AppButton), warnIfMissed: false);
    expect(tapped, isFalse);
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/widgets/feedback/app_button_test.dart`
Expected: FAIL — file not found.

- [ ] **Step 3: Implement**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

enum AppButtonVariant { primary, secondary, outline, text, destructive, google }
enum AppButtonSize { large, medium }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.large,
    this.icon,
    this.loading = false,
    this.onPressed,
    this.expand = true,
  });

  final String label;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final bool loading;
  final VoidCallback? onPressed;
  final bool expand;

  double get _height => size == AppButtonSize.large ? 56 : 48;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final disabled = onPressed == null || loading;

    final (Color bg, Color fg, BoxBorder? border) = switch (variant) {
      AppButtonVariant.primary => (colors.primary, colors.onPrimary, null),
      AppButtonVariant.secondary => (colors.primaryContainer, colors.primary, null),
      AppButtonVariant.outline => (Colors.transparent, colors.primary, Border.all(color: colors.border)),
      AppButtonVariant.text => (Colors.transparent, colors.primary, null),
      AppButtonVariant.destructive => (colors.danger, Colors.white, null),
      AppButtonVariant.google => (colors.surface, colors.textPrimary, Border.all(color: colors.border)),
    };

    final child = loading
        ? SizedBox(
            width: 20, height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4, valueColor: AlwaysStoppedAnimation(fg)),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, color: fg, size: 20), const SizedBox(width: AppSpacing.sm)],
              Text(label, style: AppTypography.labelMedium.copyWith(color: fg, fontSize: 15)),
            ],
          );

    return SizedBox(
      width: expand ? double.infinity : null,
      height: _height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: disabled ? bg.withValues(alpha: 0.5) : bg,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: border,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.full),
            onTap: disabled ? null : onPressed,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/widgets/feedback/app_button_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/feedback/app_button.dart test/widgets/feedback/app_button_test.dart
git commit -m "feat: add AppButton widget"
```

---

## Task 10: EmptyState and SkeletonLoader

**Files:**
- Create: `lib/widgets/feedback/empty_state.dart`
- Create: `lib/widgets/feedback/skeleton_loader.dart`
- Test: `test/widgets/feedback/empty_state_test.dart`

**Interfaces:**
- Consumes: `AppButton` (Task 9), `context.colors`.
- Produces: `EmptyState({icon, title, subtitle, actionLabel, onAction})`. `SkeletonBox({width, height, radius})`, `SkeletonListTile()` (matches `TransactionTile` layout height for loading states).

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/empty_state.dart';

void main() {
  testWidgets('shows title, subtitle, and action button', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: EmptyState(
          icon: Icons.receipt_long,
          title: 'No transactions yet',
          subtitle: 'Add your first expense to get started',
          actionLabel: 'Add Expense',
          onAction: () => tapped = true,
        ),
      ),
    ));
    expect(find.text('No transactions yet'), findsOneWidget);
    await tester.tap(find.text('Add Expense'));
    expect(tapped, isTrue);
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/widgets/feedback/empty_state_test.dart`
Expected: FAIL — file not found.

- [ ] **Step 3: Implement `lib/widgets/feedback/empty_state.dart`**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'app_button.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(color: colors.primaryContainer, shape: BoxShape.circle),
            child: Icon(icon, color: colors.primary, size: 32),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(title, textAlign: TextAlign.center, style: AppTypography.titleMedium.copyWith(color: colors.textPrimary)),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(subtitle!, textAlign: TextAlign.center, style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.lg),
            AppButton(label: actionLabel!, onPressed: onAction, expand: false, size: AppButtonSize.medium),
          ],
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Implement `lib/widgets/feedback/skeleton_loader.dart`**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, required this.width, required this.height, this.radius = AppRadius.sm});

  final double width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(colors.surfaceVariant, colors.border, _controller.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

class SkeletonListTile extends StatelessWidget {
  const SkeletonListTile({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          const SkeletonBox(width: 40, height: 40, radius: 12),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SkeletonBox(width: 120, height: 14),
                SizedBox(height: 6),
                SkeletonBox(width: 80, height: 12),
              ],
            ),
          ),
          const SkeletonBox(width: 50, height: 14),
        ],
      ),
    );
  }
}
```

- [ ] **Step 5: Run test, verify it passes**

Run: `flutter test test/widgets/feedback/empty_state_test.dart`
Expected: PASS

- [ ] **Step 6: Commit**

```bash
git add lib/widgets/feedback/empty_state.dart lib/widgets/feedback/skeleton_loader.dart test/widgets/feedback/empty_state_test.dart
git commit -m "feat: add EmptyState and SkeletonLoader widgets"
```

---

## Task 11: AppScaffold, AppTopBar, SectionHeader

**Files:**
- Create: `lib/widgets/layout/app_scaffold.dart`
- Create: `lib/widgets/layout/app_top_bar.dart`
- Create: `lib/widgets/layout/section_header.dart`
- Test: `test/widgets/layout/app_top_bar_test.dart`

**Interfaces:**
- Consumes: `context.colors`, `AppTypography`.
- Produces: `AppScaffold({body, topBar, bottomNav, padHorizontal})` (side padding 20 phone / 32 ≥600 width). `AppTopBar.large({title, actions})` / `AppTopBar.standard({title, onBack, actions})` implementing `PreferredSizeWidget`. `SectionHeader({label, trailingText, onTrailingTap})`.

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/layout/app_top_bar.dart';

void main() {
  testWidgets('standard variant shows back button and title', (tester) async {
    var backed = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        appBar: AppTopBar.standard(title: 'Edit Profile', onBack: () => backed = true),
      ),
    ));
    expect(find.text('Edit Profile'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    expect(backed, isTrue);
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/widgets/layout/app_top_bar_test.dart`
Expected: FAIL — file not found.

- [ ] **Step 3: Implement `lib/widgets/layout/app_scaffold.dart`**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.topBar,
    this.bottomNav,
    this.padHorizontal = true,
  });

  final Widget body;
  final PreferredSizeWidget? topBar;
  final Widget? bottomNav;
  final bool padHorizontal;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final side = width >= 600 ? 32.0 : 20.0;
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: topBar,
      body: SafeArea(
        child: padHorizontal ? Padding(padding: EdgeInsets.symmetric(horizontal: side), child: body) : body,
      ),
      bottomNavigationBar: bottomNav,
    );
  }
}
```

- [ ] **Step 4: Implement `lib/widgets/layout/app_top_bar.dart`**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

enum _Variant { large, standard, selection }

class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar.large({super.key, required this.title, this.actions})
      : _variant = _Variant.large, onBack = null, count = null, onClose = null, onSelectAll = null, onDelete = null;

  const AppTopBar.standard({super.key, required this.title, this.onBack, this.actions})
      : _variant = _Variant.standard, count = null, onClose = null, onSelectAll = null, onDelete = null;

  const AppTopBar.selection({
    super.key,
    required this.count,
    required this.onClose,
    required this.onSelectAll,
    required this.onDelete,
  })  : _variant = _Variant.selection, title = null, onBack = null, actions = null;

  final _Variant _variant;
  final String? title;
  final VoidCallback? onBack;
  final List<Widget>? actions;
  final int? count;
  final VoidCallback? onClose;
  final VoidCallback? onSelectAll;
  final VoidCallback? onDelete;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return switch (_variant) {
      _Variant.large => AppBar(
          backgroundColor: colors.background,
          elevation: 0,
          title: Text(title!, style: AppTypography.titleLarge.copyWith(color: colors.textPrimary)),
          actions: actions,
        ),
      _Variant.standard => AppBar(
          backgroundColor: colors.background,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
            onPressed: onBack ?? () => Navigator.maybePop(context),
          ),
          title: Text(title!, style: AppTypography.titleMedium.copyWith(color: colors.textPrimary)),
          centerTitle: true,
          actions: actions,
        ),
      _Variant.selection => AppBar(
          backgroundColor: colors.primaryContainer,
          elevation: 0,
          leading: IconButton(icon: Icon(Icons.close, color: colors.primary), onPressed: onClose),
          title: Text('$count selected', style: AppTypography.titleMedium.copyWith(color: colors.primary)),
          actions: [
            TextButton(onPressed: onSelectAll, child: const Text('Select All')),
            IconButton(icon: Icon(Icons.delete_outline, color: colors.danger), onPressed: onDelete),
          ],
        ),
    };
  }
}
```

- [ ] **Step 5: Implement `lib/widgets/layout/section_header.dart`**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.label, this.trailingText, this.onTrailingTap});

  final String label;
  final String? trailingText;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label.toUpperCase(), style: AppTypography.labelSmall.copyWith(color: colors.textSecondary)),
        if (trailingText != null)
          GestureDetector(
            onTap: onTrailingTap,
            child: Text(trailingText!, style: AppTypography.labelMedium.copyWith(color: colors.primary)),
          ),
      ],
    );
  }
}
```

- [ ] **Step 6: Run test, verify it passes**

Run: `flutter test test/widgets/layout/app_top_bar_test.dart`
Expected: PASS

- [ ] **Step 7: Commit**

```bash
git add lib/widgets/layout/ test/widgets/layout/app_top_bar_test.dart
git commit -m "feat: add AppScaffold, AppTopBar, and SectionHeader widgets"
```

---

## Task 12: Redesign FloatingNavBar in place

**Icon package reversal:** `phosphor_flutter` (added in Task 1) turned out to be incompatible with this project's Flutter SDK — its latest published version (2.1.0, the only one available) still tries `class PhosphorIconData extends IconData`, which fails to compile now that Flutter's `IconData` is a `final` class. No newer phosphor_flutter version exists to fix this. Confirmed by the controller running `flutter test` directly (real compile error, not a guess). Decision: drop `phosphor_flutter` entirely, use Flutter's built-in `Icons.*Rounded`/`Icons.*_outlined` family instead — no external package, no compatibility risk. This is the only task that ever consumed `phosphor_flutter`, so the blast radius is contained to this task and the dependency removal below.

**Files:**
- Modify: `lib/widgets/floating_nav_bar.dart` (full rewrite, same public API: `FloatingNavBar({currentIndex})`)
- Modify: `pubspec.yaml` (remove the `phosphor_flutter: ^2.1.0` line added in Task 1)
- Test: `test/widgets/floating_nav_bar_test.dart`

**Interfaces:**
- Consumes: `context.colors`.
- Produces: same public constructor as today (`FloatingNavBar(currentIndex: int)`) so no call sites need updating; behavior (4 tabs + center FAB pushing `/add_expense`, `pushReplacementNamed` for tabs) is unchanged, only visuals move to token-driven pill bar with `primaryContainer` active state.

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/floating_nav_bar.dart';

void main() {
  testWidgets('active tab shows filled icon and label; inactive tabs show outline icon only', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(body: Stack(children: [FloatingNavBar(currentIndex: 0)])),
    ));
    // Active tab (Home, index 0): label visible, filled icon.
    expect(find.text('Home'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    // Inactive tabs: outline icon present, no label text (spec §9.2: "Inactive: outline icon only").
    expect(find.text('History'), findsNothing);
    expect(find.text('Analytics'), findsNothing);
    expect(find.text('Profile'), findsNothing);
    expect(find.byIcon(Icons.receipt_long_outlined), findsOneWidget);
    expect(find.byIcon(Icons.analytics_outlined), findsOneWidget);
    expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/widgets/floating_nav_bar_test.dart`
Expected: FAIL (current bar has no visible text labels the same way, or file assertions mismatch) — confirms we're driving the rewrite.

- [ ] **Step 3: Implement**

Replace the full contents of `lib/widgets/floating_nav_bar.dart`:

```dart
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({super.key, required this.currentIndex, this.visible = true});

  final int currentIndex;
  final bool visible;

  static const _tabs = [
    (label: 'Home', route: '/home_dashboard', icon: Icons.home_outlined, iconFilled: Icons.home_rounded),
    (label: 'History', route: '/transactions_history', icon: Icons.receipt_long_outlined, iconFilled: Icons.receipt_long_rounded),
    (label: 'Analytics', route: '/analytics', icon: Icons.analytics_outlined, iconFilled: Icons.analytics_rounded),
    (label: 'Profile', route: '/profile', icon: Icons.person_outline_rounded, iconFilled: Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Positioned(
      left: AppSpacing.lg,
      right: AppSpacing.lg,
      bottom: AppSpacing.lg,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 220),
        offset: visible ? Offset.zero : const Offset(0, 1.4),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Container(
              height: 72,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.full),
                boxShadow: AppShadows.floating(Theme.of(context).brightness),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _tab(context, 0),
                  _tab(context, 1),
                  const SizedBox(width: 56),
                  _tab(context, 2),
                  _tab(context, 3),
                ],
              ),
            ),
            Positioned(
              top: -20,
              child: GestureDetector(
                onTap: () => Navigator.pushNamed(context, '/add_expense'),
                child: Container(
                  width: 56, height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: colors.brandGradient),
                    boxShadow: AppShadows.floating(Theme.of(context).brightness),
                  ),
                  child: const Icon(Icons.add, color: Colors.white, size: 26),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int index) {
    final colors = context.colors;
    final tab = _tabs[index];
    final active = index == currentIndex;
    return GestureDetector(
      onTap: active ? null : () => Navigator.pushReplacementNamed(context, tab.route),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
        decoration: BoxDecoration(
          color: active ? colors.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(active ? tab.iconFilled : tab.icon, size: 22, color: active ? colors.primary : colors.textSecondary),
            if (active) ...[
              const SizedBox(height: 2),
              Text(tab.label, style: AppTypography.labelSmall.copyWith(color: colors.primary, fontSize: 10)),
            ],
          ],
        ),
      ),
    );
  }
}
```

- [ ] **Step 4: Remove the phosphor_flutter dependency**

Delete the `phosphor_flutter: ^2.1.0` line from `pubspec.yaml` (added in Task 1, no longer used anywhere). Run `flutter pub get` to update `pubspec.lock`.

- [ ] **Step 5: Run test, verify it passes**

Run: `flutter test test/widgets/floating_nav_bar_test.dart`
Expected: PASS

- [ ] **Step 6: Run the full test suite (this widget is already used by `home_dashboard.dart`)**

Run: `flutter test`
Expected: PASS, except `test/widget_test.dart`'s pre-existing "App smoke test" failure (a Firebase-init issue in test setup, unrelated to this project — ruled pre-existing and out of scope in Task 4). Every other test, including this task's, should be green.

- [ ] **Step 7: Commit**

```bash
git add lib/widgets/floating_nav_bar.dart pubspec.yaml pubspec.lock test/widgets/floating_nav_bar_test.dart
git commit -m "feat: redesign FloatingNavBar with design tokens, drop phosphor_flutter"
```

---

## Task 13: AppTextField

**Files:**
- Create: `lib/widgets/inputs/app_text_field.dart`
- Test: `test/widgets/inputs/app_text_field_test.dart`

**Interfaces:**
- Consumes: `context.colors`, `AppTypography`.
- Produces: `AppTextField({label, controller, hint, prefixIcon, obscureText, showObscureToggle, helperText, errorText, enabled, readOnly, keyboardType, maxLines, onChanged, onTap, autofocus})`.

- [ ] **Step 1: Write the failing test**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/app_text_field.dart';

void main() {
  testWidgets('shows label and error text', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: AppTextField(label: 'Email', errorText: 'Required')),
    ));
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Required'), findsOneWidget);
  });

  testWidgets('obscure toggle flips visibility icon', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: AppTextField(label: 'Password', obscureText: true, showObscureToggle: true)),
    ));
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run test, verify it fails**

Run: `flutter test test/widgets/inputs/app_text_field_test.dart`
Expected: FAIL — file not found.

- [ ] **Step 3: Implement**

```dart
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.prefixIcon,
    this.obscureText = false,
    this.showObscureToggle = false,
    this.helperText,
    this.errorText,
    this.enabled = true,
    this.readOnly = false,
    this.keyboardType,
    this.maxLines = 1,
    this.onChanged,
    this.onTap,
    this.autofocus = false,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final IconData? prefixIcon;
  final bool obscureText;
  final bool showObscureToggle;
  final String? helperText;
  final String? errorText;
  final bool enabled;
  final bool readOnly;
  final TextInputType? keyboardType;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final bool autofocus;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _obscured = widget.obscureText;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasError = widget.errorText != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
        const SizedBox(height: AppSpacing.xs),
        TextField(
          controller: widget.controller,
          obscureText: _obscured,
          enabled: widget.enabled,
          readOnly: widget.readOnly,
          keyboardType: widget.keyboardType,
          maxLines: widget.maxLines,
          autofocus: widget.autofocus,
          onChanged: widget.onChanged,
          onTap: widget.onTap,
          style: AppTypography.bodyLarge.copyWith(color: colors.textPrimary),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: AppTypography.bodyLarge.copyWith(color: colors.textDisabled),
            filled: true,
            fillColor: colors.surfaceVariant,
            prefixIcon: widget.prefixIcon != null ? Icon(widget.prefixIcon, color: colors.textSecondary, size: 20) : null,
            suffixIcon: widget.showObscureToggle
                ? IconButton(
                    icon: Icon(_obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: colors.textSecondary),
                    onPressed: () => setState(() => _obscured = !_obscured),
                  )
                : null,
            contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.sm), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              borderSide: BorderSide(color: hasError ? colors.danger : Colors.transparent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              borderSide: BorderSide(color: hasError ? colors.danger : colors.primary, width: 1.5),
            ),
          ),
        ),
        if (widget.errorText != null || widget.helperText != null) ...[
          const SizedBox(height: 4),
          Text(
            widget.errorText ?? widget.helperText!,
            style: AppTypography.bodyMedium.copyWith(color: hasError ? colors.danger : colors.textSecondary, fontSize: 12),
          ),
        ],
      ],
    );
  }
}
```

- [ ] **Step 4: Run test, verify it passes**

Run: `flutter test test/widgets/inputs/app_text_field_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/inputs/app_text_field.dart test/widgets/inputs/app_text_field_test.dart
git commit -m "feat: add AppTextField widget"
```

---

## Task 14: Redesign Splash Screen

**Files:**
- Modify: `lib/screens/splash_screen.dart` (full rewrite of the `build` method and decorative classes; keep `_SplashScreenState`'s `_initializeApp`/navigation logic byte-for-byte)
- Test: manual (splash has time-based navigation; no new widget test — verified via Step 2 below plus the full-app smoke test)

**Interfaces:**
- Consumes: `context.colors` (Task 3), `AppTypography` (Task 4). No other new widgets needed — splash is a full-bleed brand moment per spec §10 "01 — Splash Screen".

- [ ] **Step 1: Replace the `build` method and remove now-unused decorative painter classes**

Keep `_SplashScreenState` fields/`initState`/`_initializeApp`/`dispose` exactly as they are (lines 16–138 of the current file) — only `build` (and the helper classes below it) change. Replace `lib/screens/splash_screen.dart:140-679` with:

```dart
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors.brandGradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 2),
                ScaleTransition(
                  scale: _logoScale,
                  child: FadeTransition(
                    opacity: _logoOpacity,
                    child: Container(
                      width: 120, height: 120,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 30, offset: const Offset(0, 12))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: Image.asset('assets/images/logo2.png', fit: BoxFit.cover),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Text(kAppDisplayName.toUpperCase(),
                    style: AppTypography.displayMoney.copyWith(color: Colors.white, fontSize: 34, letterSpacing: 2)),
                const SizedBox(height: 8),
                Text('Know where your money goes.',
                    style: AppTypography.bodyMedium.copyWith(color: Colors.white.withValues(alpha: 0.8))),
                const Spacer(flex: 3),
                const SizedBox(
                  width: 28, height: 28,
                  child: CircularProgressIndicator(strokeWidth: 2.4, valueColor: AlwaysStoppedAnimation(Colors.white)),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

Remove the trailing decorative classes (`_LogoCard`, `_MeshGridPainter`, `_GlowOrb`, `_OrbitRingPainter`, `_WaveLoader`, `_IndeterminateShimmerBar`) — they're no longer referenced. Also remove now-unused fields/controllers that only fed those classes (`_ambientController`, `_breathController`, `_ringsController`, `_waveController`, `_shimmerController` and their `initState`/`dispose` lines) since the new build no longer animates them — keep `_gateController`, `_fadeController`/`_fadeAnimation`, `_logoController`/`_logoScale`/`_logoOpacity` (still used above). Remove the now-unused `import 'dart:math' as math;` and add:

```dart
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
```

- [ ] **Step 2: Run the app and verify the splash screen**

Run: `flutter analyze lib/screens/splash_screen.dart`
Expected: 0 issues (catches any leftover unused-field/import from the trim in Step 1).

Run: `flutter test`
Expected: PASS (splash has no dedicated widget test since it navigates on a timer against live providers; the full-app smoke test in `test/widget_test.dart` still boots `ExpenseTrackerApp` successfully).

- [ ] **Step 3: Commit**

```bash
git add lib/screens/splash_screen.dart
git commit -m "feat: redesign splash screen with brand gradient and tokens"
```

---

## Task 15: Redesign Login Screen

**Files:**
- Modify: `lib/screens/login_screen.dart` (rewrite `build`; keep all state fields and methods — `_handleLogin`, `_handleGoogleSignIn`, `_loadSavedCredentials`, `_saveCredentials`, `_showForgotPasswordDialog` — unchanged)

**Interfaces:**
- Consumes: `AppTextField` (Task 13), `AppButton` (Task 9), `context.colors`/`AppTypography`.

- [ ] **Step 1: Replace the `build` method**

Keep everything above `build` (lines 1–262) exactly as-is. Replace `lib/screens/login_screen.dart:264-660` (the `build` method) with:

```dart
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final authProvider = Provider.of<AuthProvider>(context);

    return AppScaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: Image.asset('assets/images/logo2.png', width: 88, height: 88, fit: BoxFit.cover),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text('Welcome back', style: AppTypography.titleLarge.copyWith(color: colors.textPrimary)),
            const SizedBox(height: AppSpacing.xs),
            Text('Sign in to continue tracking', style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
            const SizedBox(height: AppSpacing.xxxl),
            AppTextField(
              label: 'Email',
              controller: _emailController,
              hint: 'name@example.com',
              prefixIcon: Icons.mail_outline,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: 'Password',
              controller: _passwordController,
              hint: 'Enter your password',
              prefixIcon: Icons.lock_outline,
              obscureText: true,
              showObscureToggle: true,
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                SizedBox(
                  width: 22, height: 22,
                  child: Checkbox(
                    value: _rememberMe,
                    onChanged: (v) => setState(() => _rememberMe = v ?? false),
                    activeColor: colors.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text('Remember me', style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
                const Spacer(),
                GestureDetector(
                  onTap: () => _showForgotPasswordDialog(context),
                  child: Text('Forgot Password?', style: AppTypography.labelMedium.copyWith(color: colors.primary)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            AppButton(
              label: 'Sign In',
              loading: authProvider.isLoading,
              onPressed: authProvider.isLoading ? null : _handleLogin,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Row(
                children: [
                  Expanded(child: Divider(color: colors.border)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    child: Text('OR', style: AppTypography.labelSmall.copyWith(color: colors.textSecondary)),
                  ),
                  Expanded(child: Divider(color: colors.border)),
                ],
              ),
            ),
            AppButton(
              label: 'Continue with Google',
              variant: AppButtonVariant.google,
              expand: false,
              loading: false,
              onPressed: authProvider.isLoading ? null : _handleGoogleSignIn,
            ),
            const SizedBox(height: AppSpacing.xxl),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text("Don't have an account? ", style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
                GestureDetector(
                  onTap: () => Navigator.pushNamed(context, '/register_screen'),
                  child: Text('Sign up', style: AppTypography.labelMedium.copyWith(color: colors.primary)),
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

Add imports at the top of the file:

```dart
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/feedback/app_button.dart';
```

Remove the now-unused `import '../widgets/app_animations.dart';` if `ScreenEntrance`/`StaggeredColumn` are no longer referenced (they aren't, in the replaced `build`).

- [ ] **Step 2: Run analyze and the full test suite**

Run: `flutter analyze lib/screens/login_screen.dart`
Expected: 0 issues.

Run: `flutter test`
Expected: PASS.

- [ ] **Step 3: Commit**

```bash
git add lib/screens/login_screen.dart
git commit -m "feat: redesign login screen with AppTextField/AppButton"
```

---

## Task 16: Redesign Register Screen

**Files:**
- Modify: `lib/screens/register_screen.dart` (rewrite `build`; keep `_handleRegister` and all state/controllers unchanged; keep Google sign-in commented out, matching current behavior)

**Interfaces:**
- Consumes: `AppTextField` (Task 13), `AppButton` (Task 9), `AppTopBar.standard` (Task 11), `context.colors`/`AppTypography`.

- [ ] **Step 1: Replace the `build` method**

Keep lines 1–79 (state, `dispose`, commented-out Google handler, `_handleRegister`) exactly as-is. Replace the `build` method with:

```dart
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final authProvider = Provider.of<AuthProvider>(context);

    return AppScaffold(
      topBar: AppTopBar.standard(title: 'Create your account', onBack: () => Navigator.pop(context)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Start tracking in less than a minute',
                style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
            const SizedBox(height: AppSpacing.xxl),
            AppTextField(label: 'Full name', controller: _nameController, hint: 'John Doe', prefixIcon: Icons.person_outline),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: 'Email',
              controller: _emailController,
              hint: 'name@example.com',
              prefixIcon: Icons.mail_outline,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: 'Password',
              controller: _passwordController,
              hint: '••••••••',
              prefixIcon: Icons.lock_outline,
              obscureText: true,
              showObscureToggle: true,
            ),
            const SizedBox(height: AppSpacing.xxl),
            AppButton(
              label: 'Create Account',
              loading: authProvider.isLoading,
              onPressed: authProvider.isLoading ? null : _handleRegister,
            ),
            const SizedBox(height: AppSpacing.xxl),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Already have an account? ', style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Text('Sign in', style: AppTypography.labelMedium.copyWith(color: colors.primary)),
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

Add imports:

```dart
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/feedback/app_button.dart';
```

Remove `import '../widgets/app_animations.dart';` if no longer referenced.

- [ ] **Step 2: Run analyze and the full test suite**

Run: `flutter analyze lib/screens/register_screen.dart && flutter test`
Expected: 0 issues, all tests PASS.

- [ ] **Step 3: Commit**

```bash
git add lib/screens/register_screen.dart
git commit -m "feat: redesign register screen with AppTextField/AppButton"
```

---

## Task 17: Redesign Home Dashboard

**Files:**
- Modify: `lib/screens/home_dashboard.dart` (rewrite `build` and the two private helper builders; keep `initState`'s provider-fetch block and `_deletePendingId` logic unchanged)

**Interfaces:**
- Consumes: `BalanceHeroCard`, `StatCard` (Task 7), `TransactionTile` (Task 8), `CategoryIcon`, `ProgressBarWithLabel` (Task 6), `EmptyState` (Task 10), `SectionHeader` (Task 11), `FloatingNavBar` (Task 12).

- [ ] **Step 1: Replace the `build` method and the two private helpers**

Keep `_HomeDashboardState.initState` (lines 27–48) unchanged. Replace `lib/screens/home_dashboard.dart:50-1006` (the `build` method plus `_buildCategoryCircle`/`_buildBudgetCard`) with:

```dart
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final authProvider = Provider.of<AuthProvider>(context);
    final currencySymbol = authProvider.currencySymbol;
    final txProvider = Provider.of<TransactionProvider>(context);
    final budgetProvider = Provider.of<BudgetProvider>(context);
    final catProvider = Provider.of<CategoryProvider>(context);
    final customCats = catProvider.customCategories;

    return RootBackHandler(
      child: Scaffold(
        backgroundColor: colors.background,
        body: Stack(
          children: [
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(context, '/profile'),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: colors.primaryContainer,
                            backgroundImage: authProvider.userProfilePicUrl != null
                                ? NetworkImage(authProvider.userProfilePicUrl!)
                                : null,
                            child: authProvider.userProfilePicUrl == null
                                ? Text(
                                    authProvider.userName.isNotEmpty ? authProvider.userName[0].toUpperCase() : 'U',
                                    style: AppTypography.titleMedium.copyWith(color: colors.primary),
                                  )
                                : null,
                          ),
                        ),
                        const Spacer(),
                        Text('Costly', style: AppTypography.titleLarge.copyWith(color: colors.textPrimary)),
                        const Spacer(),
                        IconButton(
                          onPressed: () => Navigator.pushNamed(context, '/notification_settings'),
                          icon: Icon(Icons.notifications_outlined, color: colors.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(onPressed: txProvider.goToPreviousMonth, icon: const Icon(Icons.chevron_left_rounded)),
                        Text(DateFormat('MMMM yyyy').format(txProvider.selectedMonth),
                            style: AppTypography.titleMedium.copyWith(color: colors.textPrimary)),
                        IconButton(
                          onPressed: txProvider.canGoToNextMonth ? txProvider.goToNextMonth : null,
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    BalanceHeroCard(
                      balance: txProvider.currentBalance,
                      income: txProvider.totalIncome,
                      expense: txProvider.totalExpenses,
                      currencySymbol: currencySymbol,
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      children: [
                        Expanded(
                          child: StatCard(
                            icon: Icons.arrow_downward_rounded,
                            label: 'RECEIVED',
                            amount: txProvider.totalIncome,
                            type: MoneyType.income,
                            currencySymbol: currencySymbol,
                            onTap: () => Navigator.pushNamed(context, '/income_list'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: StatCard(
                            icon: Icons.arrow_upward_rounded,
                            label: 'EXPENSES',
                            amount: txProvider.totalExpenses,
                            type: MoneyType.expense,
                            currencySymbol: currencySymbol,
                            onTap: () => Navigator.pushNamed(context, '/expense_list'),
                          ),
                        ),
                      ],
                    ),
                    if (budgetProvider.hasOverallBudget) ...[
                      const SizedBox(height: AppSpacing.lg),
                      GestureDetector(
                        onTap: () => Navigator.pushNamed(context, '/budget_settings'),
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            boxShadow: AppShadows.card(Theme.of(context).brightness),
                          ),
                          child: ProgressBarWithLabel(
                            label: 'Monthly Budget',
                            spent: txProvider.totalExpenses,
                            limit: budgetProvider.budget!.overall,
                            currencySymbol: currencySymbol,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xxl),
                    Row(
                      children: [
                        Expanded(child: _quickAction(context, icon: Icons.remove_circle_outline, label: 'Add Expense', color: colors.expense, onTap: () => Navigator.pushNamed(context, '/add_expense'))),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: _quickAction(context, icon: Icons.add_circle_outline, label: 'Add Income', color: colors.income, onTap: () => Navigator.pushNamed(context, '/add_income'))),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: _quickAction(context, icon: Icons.pie_chart_outline, label: 'Budgets', color: colors.primary, onTap: () => Navigator.pushNamed(context, '/budget_settings'))),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: _quickAction(context, icon: Icons.savings_outlined, label: 'Goals', color: colors.accent, onTap: () => Navigator.pushNamed(context, '/savings_goals'))),
                      ],
                    ),
                    Builder(builder: (context) {
                      final usedCategories = <String>{for (final tx in txProvider.transactions) tx.category}.toList();
                      if (usedCategories.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xxl),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SectionHeader(label: 'Categories'),
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.lg,
                              runSpacing: AppSpacing.lg,
                              children: usedCategories.map((cat) {
                                final color = getCategoryColor(cat, customCats);
                                final icon = getCategoryIconByName(cat, customCats);
                                final count = txProvider.transactions.where((tx) => tx.category == cat).length;
                                return GestureDetector(
                                  onTap: () => Navigator.pushNamed(context, '/transactions_history', arguments: cat),
                                  child: Column(
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          CategoryIcon(icon: icon, color: color, size: 56),
                                          if (count > 0)
                                            Positioned(
                                              top: -4, right: -4,
                                              child: Container(
                                                padding: const EdgeInsets.all(4),
                                                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                                                decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: colors.surface, width: 2)),
                                                child: Center(child: Text('$count', style: AppTypography.labelSmall.copyWith(color: Colors.white, fontSize: 9))),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(cat, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: AppSpacing.xxl),
                    SectionHeader(label: 'Recent Transactions', trailingText: 'See all', onTrailingTap: () => Navigator.pushNamed(context, '/transactions_history')),
                    const SizedBox(height: AppSpacing.md),
                    if (txProvider.recentTransactions.isEmpty)
                      const EmptyState(
                        icon: Icons.receipt_long,
                        title: 'No transactions yet',
                        subtitle: 'Add your first expense to get started',
                      )
                    else
                      ...txProvider.recentTransactions.map((tx) {
                        final isIncome = tx.type == 'income';
                        final catColor = getCategoryColor(tx.category, customCats);
                        final catIcon = getCategoryIconByName(tx.category, customCats);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: TransactionTile(
                            title: tx.title,
                            subtitle: '${tx.category} · ${DateFormat('MMM d').format(tx.date)}',
                            amount: tx.amount,
                            type: isIncome ? MoneyType.income : MoneyType.expense,
                            icon: catIcon,
                            iconColor: isIncome ? colors.primary : catColor,
                            currencySymbol: currencySymbol,
                            tags: tx.tags,
                            onTap: () => Navigator.pushNamed(context, '/edit_transaction', arguments: tx),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
            const FloatingNavBar(currentIndex: 0),
          ],
        ),
      ),
    );
  }

  Widget _quickAction(BuildContext context, {required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          boxShadow: AppShadows.card(Theme.of(context).brightness),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(label, textAlign: TextAlign.center, style: AppTypography.labelSmall.copyWith(color: colors.textSecondary, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}
```

Add imports:

```dart
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/money/balance_hero_card.dart';
import '../widgets/money/stat_card.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/money/transaction_tile.dart';
import '../widgets/progress/progress_bar_with_label.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/layout/section_header.dart';
```

`_quickAction` is a private helper method on `_HomeDashboardState` (same pattern as the old `_buildCategoryCircle`/`_buildBudgetCard`) — not a new shared widget, since only this screen uses this exact 4-tile layout.

Remove the old `_buildBudgetCard` (folded into the inline budget card above) — `_buildCategoryCircle` is replaced by the inline category `Wrap` above, and its count-badge visual is preserved there. Keep the `RecurringTransactionProvider`/`SavingsGoalProvider`/`DebtProvider` imports — `initState`'s fetches still use them. Drop `import '../widgets/app_animations.dart';` and `import '../utils/top_toast.dart';` only if nothing else in the file references `ScreenEntrance`/`StaggeredColumn`/`showTopToast` after this rewrite — the category-tap-to-delete micro-interaction (`_deletePendingId`, long-press-then-tap-to-delete on a recent-transaction tile) is dropped in this pass since it's not part of the new `TransactionTile` gesture contract (single tap = edit, long-press = selection mode, per spec §9.3); deleting from Home now happens via History's bulk-selection mode instead. Remove the now-unused `_deletePendingId` field and its `setState` calls along with it.

- [ ] **Step 2: Run analyze and the full test suite**

Run: `flutter analyze lib/screens/home_dashboard.dart && flutter test`
Expected: 0 issues, all tests PASS.

- [ ] **Step 3: Commit**

```bash
git add lib/screens/home_dashboard.dart
git commit -m "feat: redesign home dashboard with shared money/layout widgets"
```

---

## Task 18: Full verification pass

**Files:** none (verification only)

- [ ] **Step 1: Static analysis**

Run: `flutter analyze`
Expected: 0 issues across the whole project.

- [ ] **Step 2: Full test suite**

Run: `flutter test`
Expected: all PASS (theme tests, widget tests, existing smoke test).

- [ ] **Step 3: Manual smoke check**

Run: `flutter run` (any connected device/emulator) and walk: splash → login → (create account via register) → home dashboard. Confirm: brand gradient renders, balance/income/expense figures show correct sign and color, nav bar shows 4 tabs + center FAB, tapping FAB opens Add Expense, tapping a transaction navigates to Edit Transaction, dark mode (device theme or in-app toggle once Profile ships) doesn't crash.

- [ ] **Step 4: Commit (if Step 3 required fixes)**

Only if manual verification surfaced bugs needing follow-up commits — otherwise this task has nothing to commit.
