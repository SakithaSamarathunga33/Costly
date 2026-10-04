import 'package:flutter/material.dart';

/// Design tokens for the lumen-ui redesign.
///
/// Dark is lumen-ui **Midnight**. Light keeps Midnight's structure but swaps
/// the design system's warm-paper neutrals for cool ones tinted toward the
/// brand purple — the warm set read as brown next to it.
///
/// The brand purple is the only per-app identity; surfaces, borders and inks
/// derive from it.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.primary,
    required this.primaryDeep,
    required this.primaryGradientEnd,
    required this.primaryContainer,
    required this.onPrimary,
    required this.ring,
    required this.lavender,
    required this.gold,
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
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDisabled,
    required this.categoryPalette,
  });

  /// Brand purple. Identical in both themes — only the surfaces around it move.
  final Color primary;

  /// `primary` mixed 45% with black; the dark end of the brand gradient.
  final Color primaryDeep;

  /// The light end of the brand gradient. Darkened from #9B6BD6 (3.8:1) to
  /// #8557C7 (5.0:1) so white text on any point of the gradient passes AA.
  final Color primaryGradientEnd;

  /// Tinted purple surface for selected chips and soft brand fills.
  final Color primaryContainer;
  final Color onPrimary;

  /// Focus ring colour (lumen-ui `--ring`).
  final Color ring;

  /// Brand ink: the colour the brand is allowed to be as text or a glyph.
  /// Violet-300 on Midnight (the brand purple itself is too dark to read
  /// there), the brand purple itself on Warm Minimal.
  final Color lavender;

  /// Milestones and near-limit budgets. Never used for money itself.
  final Color gold;

  /// Kept as an alias of [gold] so older call sites keep compiling.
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

  /// Component outlines (inputs, outlined controls). WCAG 1.4.11 wants 3:1;
  /// [border] is decorative (cards, dividers) and intentionally softer.
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textDisabled;

  /// Category / chart tones. Purple shades, gold for bills, a neutral for Other.
  final List<Color> categoryPalette;

  bool get isDark => background.computeLuminance() < 0.5;

  // ── Derived tints ──────────────────────────────────────────────────────────
  Color get incomeTint => income.withValues(alpha: isDark ? 0.14 : 0.16);
  Color get expenseTint => expense.withValues(alpha: isDark ? 0.14 : 0.12);
  Color get warningTint => gold.withValues(alpha: isDark ? 0.14 : 0.16);
  Color get dangerTint => danger.withValues(alpha: isDark ? 0.14 : 0.12);

  /// Hint text inside inputs. [textDisabled] is ~2.1-2.8:1 and fails AA, so
  /// placeholders use the secondary ink (4.8:1 or better on the field fill).
  Color get placeholder => textSecondary;

  /// Unselected radio / checkbox glyphs: a graphic, so 3:1 is the bar.
  Color get unselectedGlyph => borderStrong;

  Color get warningInk => gold;
  Color get accentInk => gold;
  Color get scrim => isDark ? const Color(0xA60B0B14) : const Color(0x801B1922);

  /// Fill behind the nav bar and modal sheets (blurred).
  Color get glassSurface => surface.withValues(alpha: isDark ? 0.72 : 0.78);

  /// 1-px stroke on glass edges — `foreground` at ~9%.
  Color get glassStroke => textPrimary.withValues(alpha: isDark ? 0.09 : 0.08);

  /// Soft primary-tinted glow used under the hero card and the FAB.
  Color get cardGlow => primary.withValues(alpha: isDark ? 0.70 : 0.40);

  Color get shimmerBase => surfaceVariant;
  Color get shimmerHighlight => isDark
      ? Color.lerp(surfaceVariant, primary, 0.24)!
      : Color.lerp(surfaceVariant, Colors.white, 0.55)!;

  /// The one brand gradient: 135°, deep → primary → light.
  LinearGradient get gradient => LinearGradient(
        colors: [primaryDeep, primary, primaryGradientEnd],
        stops: const [0.0, 0.62, 1.0],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Same ramp at the 140° the hero card uses.
  LinearGradient get heroGradient => LinearGradient(
        colors: [primaryDeep, primary, primaryGradientEnd],
        stops: const [0.0, 0.62, 1.0],
        begin: const Alignment(-0.9, -1),
        end: const Alignment(0.9, 1),
      );

  /// Two-stop ramp for small fills (pills, bars, rings).
  LinearGradient get pillGradient => LinearGradient(
        colors: [primary, primaryGradientEnd],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Category tones are stored at their Midnight value. Warm Minimal darkens
  /// them 38% so an icon or a chart segment still reads on white paper.
  Color categoryTone(Color stored) =>
      isDark ? stored : Color.lerp(stored, const Color(0xFF000000), 0.38)!;

  /// Budget threshold colour: purple under 80%, gold from 80%, red at 100%.
  Color budgetTone(double ratio) {
    if (ratio >= 1) return danger;
    if (ratio >= 0.8) return gold;
    return primary;
  }

  // Dark tones: violet / indigo shades, gold for bills, a neutral for "Other".
  static const List<Color> _categoryDark = [
    Color(0xFFC4B5FD), // violet-300
    Color(0xFFA5B4FC), // indigo-300
    Color(0xFFA78BFA), // violet-400
    Color(0xFFFBBF24), // amber-400
    Color(0xFF34D399), // emerald-400
    Color(0xFF7DD3FC), // sky-300
    Color(0xFFFDA4AF), // rose-300
    Color(0xFF5EEAD4), // teal-300
    Color(0xFFF0ABFC), // fuchsia-300
    Color(0xFF9893B3), // neutral
  ];

  // The same hues mixed 38% with black — what [categoryTone] computes at
  // runtime, precomputed for the light palette.
  static const List<Color> _categoryLight = [
    Color(0xFF665D85),
    Color(0xFF545D84),
    Color(0xFF564683),
    Color(0xFF84630D),
    Color(0xFF166E4E),
    Color(0xFF3E6E84),
    Color(0xFF85545A),
    Color(0xFF2D7A6E),
    Color(0xFF7E5884),
    Color(0xFF5B5771),
  ];

  factory AppColors.light() => const AppColors(
        primary: Color(0xFF6C43A8),
        primaryDeep: Color(0xFF3B2360),
        primaryGradientEnd: Color(0xFF8557C7),
        primaryContainer: Color(0xFFEFE9F9),
        onPrimary: Color(0xFFFFFFFF),
        ring: Color(0xFF8557C7),
        lavender: Color(0xFF6C43A8),
        gold: Color(0xFF84630D),
        accent: Color(0xFF84630D),
        accentContainer: Color(0xFFF4EEDE),
        income: Color(0xFF166E4E),
        expense: Color(0xFFD40008),
        warning: Color(0xFF84630D),
        danger: Color(0xFFD40008),
        info: Color(0xFF3E6E84),
        success: Color(0xFF166E4E),
        background: Color(0xFFF7F6FA),
        surface: Color(0xFFFFFFFF),
        surfaceVariant: Color(0xFFF1EFF6),
        border: Color(0xFFE7E4EF),
        borderStrong: Color(0xFF85808F),
        textPrimary: Color(0xFF1B1922),
        textSecondary: Color(0xFF6B6777),
        textDisabled: Color(0xFFA9A5B5),
        categoryPalette: _categoryLight,
      );

  factory AppColors.dark() => const AppColors(
        primary: Color(0xFF6C43A8),
        primaryDeep: Color(0xFF3B2360),
        primaryGradientEnd: Color(0xFF8557C7),
        primaryContainer: Color(0xFF2A2140),
        onPrimary: Color(0xFFFFFFFF),
        ring: Color(0xFF8557C7),
        lavender: Color(0xFFC4B5FD),
        gold: Color(0xFFFBBF24),
        accent: Color(0xFFFBBF24),
        accentContainer: Color(0xFF332611),
        income: Color(0xFF34D399),
        expense: Color(0xFFFF6467),
        warning: Color(0xFFFBBF24),
        danger: Color(0xFFFF6467),
        info: Color(0xFF7DD3FC),
        success: Color(0xFF34D399),
        background: Color(0xFF0B0B14),
        surface: Color(0xFF14141F),
        surfaceVariant: Color(0xFF1C1C2B),
        border: Color(0xFF25253A),
        borderStrong: Color(0xFF6A6A8C),
        textPrimary: Color(0xFFF5F3FF),
        textSecondary: Color(0xFF9893B3),
        textDisabled: Color(0xFF5E5A78),
        categoryPalette: _categoryDark,
      );

  @override
  AppColors copyWith({
    Color? primary,
    Color? primaryDeep,
    Color? primaryGradientEnd,
    Color? primaryContainer,
    Color? onPrimary,
    Color? ring,
    Color? lavender,
    Color? gold,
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
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textDisabled,
    List<Color>? categoryPalette,
  }) {
    return AppColors(
      primary: primary ?? this.primary,
      primaryDeep: primaryDeep ?? this.primaryDeep,
      primaryGradientEnd: primaryGradientEnd ?? this.primaryGradientEnd,
      primaryContainer: primaryContainer ?? this.primaryContainer,
      onPrimary: onPrimary ?? this.onPrimary,
      ring: ring ?? this.ring,
      lavender: lavender ?? this.lavender,
      gold: gold ?? this.gold,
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
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textDisabled: textDisabled ?? this.textDisabled,
      categoryPalette: categoryPalette ?? this.categoryPalette,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      primary: c(primary, other.primary),
      primaryDeep: c(primaryDeep, other.primaryDeep),
      primaryGradientEnd: c(primaryGradientEnd, other.primaryGradientEnd),
      primaryContainer: c(primaryContainer, other.primaryContainer),
      onPrimary: c(onPrimary, other.onPrimary),
      ring: c(ring, other.ring),
      lavender: c(lavender, other.lavender),
      gold: c(gold, other.gold),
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
      borderStrong: c(borderStrong, other.borderStrong),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textDisabled: c(textDisabled, other.textDisabled),
      categoryPalette: t < 0.5 ? categoryPalette : other.categoryPalette,
    );
  }
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
