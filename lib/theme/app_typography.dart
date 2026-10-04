import 'package:flutter/material.dart';

enum MoneySize { display, headline, title, body }

class AppTypography {
  AppTypography._();

  /// Geist (bundled, `assets/fonts/`) carries headings and every money figure;
  /// Inter (bundled) carries body copy and labels. Both come from lumen-ui.
  static const String headingFamily = 'Geist';

  static const TextStyle _heading = TextStyle(fontFamily: headingFamily);
  static const String bodyFamily = 'Inter';
  static const TextStyle _base = TextStyle(fontFamily: bodyFamily);

  /// Amounts are always tabular so columns of numbers line up.
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  // ── Headings (Geist 600) ──────────────────────────────────────────────────
  static TextStyle get displayLarge => _heading.copyWith(
      fontSize: 42,
      fontWeight: FontWeight.w600,
      height: 1.02,
      letterSpacing: -1.47);
  static TextStyle get displayMoney => _heading.copyWith(
      fontSize: 46,
      fontWeight: FontWeight.w600,
      height: 1.0,
      letterSpacing: -1.61,
      fontFeatures: tabular);
  static TextStyle get headlineMoney => _heading.copyWith(
      fontSize: 28,
      fontWeight: FontWeight.w600,
      height: 1.1,
      letterSpacing: -0.84,
      fontFeatures: tabular);
  static TextStyle get screenTitle => _heading.copyWith(
      fontSize: 32,
      fontWeight: FontWeight.w600,
      height: 1.05,
      letterSpacing: -0.96);
  static TextStyle get titleLarge => _heading.copyWith(
      fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.44);
  static TextStyle get titleMedium => _heading.copyWith(
      fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.17);

  // ── Body (Inter) ──────────────────────────────────────────────────────────
  static TextStyle get bodyLarge =>
      _base.copyWith(fontSize: 16, fontWeight: FontWeight.w500);
  static TextStyle get bodyMedium =>
      _base.copyWith(fontSize: 14, fontWeight: FontWeight.w400, height: 1.5);
  static TextStyle get bodySmall =>
      _base.copyWith(fontSize: 13, fontWeight: FontWeight.w400);
  static TextStyle get labelLarge =>
      _base.copyWith(fontSize: 15, fontWeight: FontWeight.w600);
  static TextStyle get labelMedium =>
      _base.copyWith(fontSize: 13, fontWeight: FontWeight.w500);

  /// Section headers: 12/600, wide tracking, drawn uppercase by the widget.
  static TextStyle get labelSmall => _base.copyWith(
      fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.44);

  /// Eyebrow inside the hero card — 11/600 with even wider tracking.
  static TextStyle get overline => _base.copyWith(
      fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.54);

  /// Money in Geist at four fixed sizes (hero 46, sheet input 58, card 22,
  /// row 15). `headline` doubles as the 22pt card total.
  static TextStyle moneyStyle(MoneySize size) {
    return switch (size) {
      MoneySize.display => displayMoney,
      MoneySize.headline => _heading.copyWith(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.44,
          fontFeatures: tabular),
      MoneySize.title => _heading.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.26,
          fontFeatures: tabular),
      MoneySize.body => _heading.copyWith(
          fontSize: 15, fontWeight: FontWeight.w600, fontFeatures: tabular),
    };
  }

  static TextTheme textTheme(Brightness brightness) {
    final color = brightness == Brightness.dark
        ? const Color(0xFFF5F3FF)
        : const Color(0xFF1B1922);
    return ThemeData.light()
        .textTheme
        .apply(fontFamily: bodyFamily)
        .copyWith(
          displayLarge: displayLarge,
          displayMedium: displayLarge.copyWith(fontSize: 36),
          displaySmall: screenTitle,
          headlineLarge: screenTitle,
          headlineMedium: titleLarge.copyWith(fontSize: 26),
          headlineSmall: titleLarge,
          titleLarge: titleLarge,
          titleMedium: titleMedium,
        )
        .apply(bodyColor: color, displayColor: color);
  }
}
