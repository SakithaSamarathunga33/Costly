import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';
import 'page_transitions.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(AppColors.light(), Brightness.light);
  static ThemeData get dark => _build(AppColors.dark(), Brightness.dark);

  static ThemeData _build(AppColors c, Brightness brightness) {
    final scheme =
        ColorScheme.fromSeed(seedColor: c.primary, brightness: brightness)
            .copyWith(
      primary: c.primary,
      onPrimary: c.onPrimary,
      primaryContainer: c.primaryContainer,
      onPrimaryContainer: c.isDark ? c.lavender : c.primary,
      secondary: c.gold,
      onSecondary: c.isDark ? c.background : Colors.white,
      secondaryContainer: c.accentContainer,
      surface: c.surface,
      onSurface: c.textPrimary,
      onSurfaceVariant: c.textSecondary,
      surfaceContainerLowest: c.background,
      surfaceContainerLow: c.surface,
      surfaceContainer: c.surfaceVariant,
      surfaceContainerHigh: c.surfaceVariant,
      surfaceContainerHighest: c.border,
      error: c.danger,
      onError: Colors.white,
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
      splashFactory: InkSparkle.splashFactory,
      // InkWell rows (and AppCard) only get Material's faint default focus
      // overlay; the brand ring colour makes keyboard focus visible.
      focusColor: c.ring.withValues(alpha: c.isDark ? 0.28 : 0.20),
      hoverColor: c.ring.withValues(alpha: 0.08),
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
        titleTextStyle:
            AppTypography.titleMedium.copyWith(color: c.textPrimary),
        // AppBar resolves its own icon theme from the colour scheme and ignores
        // ThemeData.iconTheme, so the axes have to be repeated here.
        iconTheme:
            IconThemeData(color: c.textPrimary, weight: 500, opticalSize: 24),
        actionsIconTheme:
            IconThemeData(color: c.textPrimary, weight: 500, opticalSize: 24),
      ),
      dividerTheme: DividerThemeData(
        color: c.border.withValues(alpha: 0.7),
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xl)),
        elevation: 0,
      ),
      // Every popup menu (the pills' dropdowns, the rows' ⋮ menus): the card
      // surface, the input radius and a hairline edge, opening under its
      // button, instead of Material's square, tinted grey default.
      popupMenuTheme: PopupMenuThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: c.isDark
            ? Colors.black.withValues(alpha: 0.6)
            : c.primary.withValues(alpha: 0.25),
        elevation: 8,
        position: PopupMenuPosition.under,
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: c.border),
        ),
        textStyle: AppTypography.bodyMedium.copyWith(color: c.textPrimary),
        labelTextStyle: WidgetStatePropertyAll(
            AppTypography.bodyMedium.copyWith(color: c.textPrimary)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
        ),
        elevation: 0,
      ),
      // Page transitions: fade + scale .98 -> 1, per the motion spec. No
      // full-page slides anywhere in the app.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeScalePageTransitionsBuilder(),
          TargetPlatform.iOS: FadeScalePageTransitionsBuilder(),
          TargetPlatform.windows: FadeScalePageTransitionsBuilder(),
          TargetPlatform.linux: FadeScalePageTransitionsBuilder(),
          TargetPlatform.macOS: FadeScalePageTransitionsBuilder(),
        },
      ),
    );
  }
}
