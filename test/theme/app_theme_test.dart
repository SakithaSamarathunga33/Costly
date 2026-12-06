import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/theme/app_typography.dart';

void main() {
  // Uses testWidgets (rather than a bare test()) because AppTypography
  // pulls fonts through google_fonts, which touches the asset bundle and
  // kicks off a background font-bytes fetch; testWidgets sets up
  // TestWidgetsFlutterBinding and drains that background work before the
  // test finalizes, whereas a bare test() leaves it to leak an unhandled
  // async error after the test body returns. The assertions themselves are
  // unchanged from the plan.
  testWidgets('AppTheme registers AppColors extension', (tester) async {
    final light = AppTheme.light.extension<AppColors>();
    final dark = AppTheme.dark.extension<AppColors>();
    expect(light!.primary, const Color(0xFF7046B8));
    expect(dark!.primary, const Color(0xFF7046B8));
    expect(light.background, const Color(0xFFF7F6FA));
    expect(dark.background, const Color(0xFF0B0B14));
  });

  testWidgets('money styles carry tabular figures', (tester) async {
    for (final size in MoneySize.values) {
      final style = AppTypography.moneyStyle(size);
      expect(style.fontFamily, AppTypography.headingFamily);
      expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
    }
    expect(AppTypography.moneyStyle(MoneySize.display).fontSize, 46);
    expect(AppTypography.moneyStyle(MoneySize.body).fontSize, 15);
  });

  testWidgets('ColorScheme is mapped from AppColors tokens', (tester) async {
    final light = AppTheme.light.colorScheme;
    final c = AppColors.light();
    expect(light.onSurface, c.textPrimary);
    expect(light.onSurfaceVariant, c.textSecondary);
    expect(light.surfaceContainerLow, c.surface);
    expect(light.surfaceContainer, c.surfaceVariant);
    expect(light.surfaceContainerHighest, c.border);
    expect(light.surfaceContainerHighest, isNot(light.surfaceContainerLow));
    expect(light.error, c.danger);
    expect(light.outline, c.borderStrong);
    expect(light.outlineVariant, c.border);
    expect(light.primaryContainer, c.primaryContainer);
    final dark = AppTheme.dark.colorScheme;
    expect(dark.onSurface, AppColors.dark().textPrimary);
    expect(dark.surface, AppColors.dark().surface);
    expect(dark.surfaceContainerHighest, AppColors.dark().border);
    expect(dark.surfaceContainerHighest, isNot(dark.surfaceContainerLow));
  });

  testWidgets('keyboard focus and hover are visible on every InkWell row',
      (tester) async {
    for (final (theme, colors) in [
      (AppTheme.light, AppColors.light()),
      (AppTheme.dark, AppColors.dark()),
    ]) {
      expect(theme.focusColor.a, greaterThanOrEqualTo(0.15));
      expect(theme.focusColor.withValues(alpha: 1), colors.ring);
      expect(theme.hoverColor.a, greaterThan(0));
      expect(theme.hoverColor.withValues(alpha: 1), colors.ring);
    }
  });
}
