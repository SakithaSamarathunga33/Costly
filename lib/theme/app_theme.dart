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
