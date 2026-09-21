import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum MoneySize { display, headline, title, body }

class AppTypography {
  AppTypography._();

  static TextStyle get _base => GoogleFonts.plusJakartaSans();

  static TextStyle get displayLarge => _base.copyWith(
      fontSize: 48, fontWeight: FontWeight.w800, height: 1.05, letterSpacing: -1.8);
  static TextStyle get displayMoney => _base.copyWith(
      fontSize: 40, fontWeight: FontWeight.w700, height: 1.1);
  static TextStyle get headlineMoney => _base.copyWith(
      fontSize: 28, fontWeight: FontWeight.w700, height: 1.15);
  static TextStyle get titleLarge =>
      _base.copyWith(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.5);
  static TextStyle get titleMedium =>
      _base.copyWith(fontSize: 17, fontWeight: FontWeight.w600);
  static TextStyle get bodyLarge =>
      _base.copyWith(fontSize: 16, fontWeight: FontWeight.w500);
  static TextStyle get bodyMedium =>
      _base.copyWith(fontSize: 14, fontWeight: FontWeight.w400);
  static TextStyle get labelMedium =>
      _base.copyWith(fontSize: 13, fontWeight: FontWeight.w600);
  static TextStyle get labelLarge =>
      _base.copyWith(fontSize: 15, fontWeight: FontWeight.w600);
  static TextStyle get labelSmall => _base.copyWith(
      fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8);
  static TextStyle get bodySmall =>
      _base.copyWith(fontSize: 12, fontWeight: FontWeight.w400);

  static TextStyle moneyStyle(MoneySize size) {
    final style = switch (size) {
      MoneySize.display => displayMoney.copyWith(letterSpacing: -1.2),
      MoneySize.headline => headlineMoney.copyWith(letterSpacing: -0.8),
      MoneySize.title => _base.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      MoneySize.body => _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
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
