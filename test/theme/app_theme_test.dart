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
    expect(light!.primary, const Color(0xFF5D3891));
    expect(dark!.primary, const Color(0xFF9B7BD1));
  });

  testWidgets('money styles carry tabular figures', (tester) async {
    final style = AppTypography.moneyStyle(MoneySize.display);
    expect(style.fontSize, 40);
    expect(style.fontFeatures, contains(const FontFeature.tabularFigures()));
  });
}
