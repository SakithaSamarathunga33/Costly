import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_spacing.dart';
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
      surfaceContainerHigh: c.border,
      surfaceContainerHighest: c.border,
      error: c.danger,
      onError: c.onPrimary,
      outline: c.borderStrong,
      outlineVariant: c.border,
    );
    return ThemeData(
      brightness: brightness,
      useMaterial3: true,
      scaffoldBackgroundColor: c.background,
      colorScheme: scheme,
      textTheme: AppTypography.textTheme(brightness),
      extensions: [c],
      // Material Symbols is a variable font. Its defaults (weight 400 at
      // optical size 48) render thin and loose at the 20-24px the app draws
      // icons at, so set the axes once here instead of per icon.
      iconTheme: IconThemeData(
        color: c.textPrimary,
        weight: 500,
        opticalSize: 24,
      ),
      // ── Global component themes ───────────────────────────────────────────
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        // AppBar resolves its own icon theme from the colour scheme and ignores
        // ThemeData.iconTheme, so the axes have to be repeated here.
        iconTheme: IconThemeData(
            color: c.textPrimary, weight: 500, opticalSize: 24),
        actionsIconTheme: IconThemeData(
            color: c.textPrimary, weight: 500, opticalSize: 24),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        elevation: 0,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
        elevation: 0,
      ),
      // Cupertino-style swipe-back transitions everywhere
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
