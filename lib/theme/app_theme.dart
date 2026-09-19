import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_typography.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(AppColors.light(), Brightness.light);
  static ThemeData get dark => _build(AppColors.dark(), Brightness.dark);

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
}
