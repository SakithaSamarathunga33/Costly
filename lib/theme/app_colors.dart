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
    required this.borderStrong,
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

  /// Component outlines (inputs, outlined controls). WCAG 1.4.11 wants 3:1; [border]
  /// is decorative (cards, dividers) and intentionally softer.
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textDisabled;
  final List<Color> categoryPalette;
  final List<Color> brandGradient;

  bool get isDark => background.computeLuminance() < 0.5;

  // Translucent tints from the design tokens (--c-income-t etc.).
  Color get incomeTint => income.withValues(alpha: isDark ? 0.14 : 0.12);
  Color get expenseTint => expense.withValues(alpha: isDark ? 0.14 : 0.12);
  Color get warningTint => warning.withValues(alpha: 0.16);
  Color get dangerTint => danger.withValues(alpha: 0.12);
  Color get warningInk => isDark ? warning : const Color(0xFFB45309);
  Color get accentInk => isDark ? accent : const Color(0xFFB45309);
  Color get scrim => isDark ? const Color(0x99000000) : const Color(0x6B1E1B26);

  // ── Glassmorphism & shimmer tokens ─────────────────────────────────────────
  /// Translucent white/dark fill for glass-style layers.
  Color get glassSurface => isDark
      ? Colors.white.withValues(alpha: 0.07)
      : Colors.white.withValues(alpha: 0.72);

  /// 1-px stroke for glass card edges.
  Color get glassStroke => isDark
      ? Colors.white.withValues(alpha: 0.10)
      : Colors.white.withValues(alpha: 0.60);

  /// Soft primary-tinted glow colour used in box shadows.
  Color get cardGlow => primary.withValues(alpha: isDark ? 0.28 : 0.18);

  /// Base colour for skeleton shimmer.
  Color get shimmerBase => isDark ? const Color(0xFF1E1A2A) : const Color(0xFFEDE9F4);

  /// Highlight colour for skeleton shimmer sweep.
  Color get shimmerHighlight => isDark ? const Color(0xFF2E2840) : const Color(0xFFF6F3FB);
  // ───────────────────────────────────────────────────────────────────────────

  LinearGradient get gradient => LinearGradient(
        colors: brandGradient,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Richer 3-stop hero gradient (slight indigo shift at the bottom).
  LinearGradient get heroGradient => LinearGradient(
        colors: isDark
            ? [const Color(0xFF2A1850), const Color(0xFF4A2880), const Color(0xFF3820A0)]
            : [brandGradient[0], brandGradient[1], const Color(0xFF6A3FCC)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.55, 1.0],
      );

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
        income: Color(0xFF15803D),
        expense: Color(0xFFD32F2F),
        warning: Color(0xFFF59E0B),
        danger: Color(0xFFDC2626),
        info: Color(0xFF3B82F6),
        success: Color(0xFF15803D),
        background: Color(0xFFF7F6FB),
        surface: Color(0xFFFFFFFF),
        surfaceVariant: Color(0xFFF1EEF6),
        border: Color(0xFFE7E3EF),
        borderStrong: Color(0xFF858199),
        textPrimary: Color(0xFF1E1B26),
        textSecondary: Color(0xFF6B6577),
        textDisabled: Color(0xFFB3ADBF),
        categoryPalette: _categoryPalette,
        brandGradient: [Color(0xFF5D3891), Color(0xFF7B52AB), Color(0xFF9B6BD6)],
      );

  // Dark gradient has no explicit hex in the spec ("slightly deeper"); derived
  // from the dark primaryContainer/primary so it stays inside the dark palette.
  factory AppColors.dark() => const AppColors(
        primary: Color(0xFFA78BDD),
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
        background: Color(0xFF0B0A12),
        surface: Color(0xFF161422),
        surfaceVariant: Color(0xFF211E2E),
        border: Color(0xFF2A2638),
        borderStrong: Color(0xFF756F8A),
        textPrimary: Color(0xFFF4F2F8),
        textSecondary: Color(0xFFA39DB0),
        textDisabled: Color(0xFF5E5869),
        categoryPalette: _categoryPalette,
        brandGradient: [Color(0xFF3B2360), Color(0xFF5D3891), Color(0xFF7B52AB)],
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
    Color? borderStrong,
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
      borderStrong: borderStrong ?? this.borderStrong,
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
      borderStrong: c(borderStrong, other.borderStrong),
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
