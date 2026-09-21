import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum MoneySize { display, headline, title, body }

class AppTypography {
  AppTypography._();

  /// Two-family pairing: Sora (geometric, distinctive numerals) for display,
  /// headings and hero amounts; Inter (screen-tuned, true tabular figures) for
  /// body, labels and row amounts.
  static TextStyle get _display => GoogleFonts.sora();
  static TextStyle get _base => GoogleFonts.inter();

  static TextStyle get displayLarge => _display.copyWith(
      fontSize: 44, fontWeight: FontWeight.w700, height: 1.08, letterSpacing: -1.6);
  static TextStyle get displayMoney => _display.copyWith(
      fontSize: 38, fontWeight: FontWeight.w700, height: 1.1);
  static TextStyle get headlineMoney => _display.copyWith(
      fontSize: 27, fontWeight: FontWeight.w700, height: 1.15);
  static TextStyle get titleLarge =>
      _display.copyWith(fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: -0.2);
  static TextStyle get titleMedium =>
      _display.copyWith(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: -0.1);
  static TextStyle get bodyLarge =>
      _base.copyWith(fontSize: 16, fontWeight: FontWeight.w500);
  static TextStyle get bodyMedium =>
      _base.copyWith(fontSize: 14, fontWeight: FontWeight.w400);
  static TextStyle get labelMedium =>
      _base.copyWith(fontSize: 13, fontWeight: FontWeight.w600);
  static TextStyle get labelLarge =>
      _base.copyWith(fontSize: 15, fontWeight: FontWeight.w600);
  static TextStyle get labelSmall => _base.copyWith(
      fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.4);
  static TextStyle get bodySmall =>
      _base.copyWith(fontSize: 12, fontWeight: FontWeight.w400);

  static TextStyle moneyStyle(MoneySize size) {
    final style = switch (size) {
      MoneySize.display => displayMoney.copyWith(letterSpacing: -1.4),
      MoneySize.headline => headlineMoney.copyWith(letterSpacing: -0.7),
      MoneySize.title => _base.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      MoneySize.body => _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
    };
    return style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  }

  static TextTheme textTheme(Brightness brightness) {
    final color = brightness == Brightness.dark
        ? const Color(0xFFF4F2F8)
        : const Color(0xFF1E1B26);
    final inter = GoogleFonts.interTextTheme();
    final sora = GoogleFonts.soraTextTheme();
    return inter
        .copyWith(
          displayLarge: sora.displayLarge,
          displayMedium: sora.displayMedium,
          displaySmall: sora.displaySmall,
          headlineLarge: sora.headlineLarge,
          headlineMedium: sora.headlineMedium,
          headlineSmall: sora.headlineSmall,
          titleLarge: sora.titleLarge,
        )
        .apply(bodyColor: color, displayColor: color);
  }
}
