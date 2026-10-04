import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_spacing.dart';

void main() {
  test('spacing steps follow the 4pt grid', () {
    expect(AppSpacing.md, 12);
    expect(AppRadius.lg, 22);
    expect(AppRadius.sheet, 32);
  });

  test('dark cards carry a border instead of a shadow; light cards get one',
      () {
    expect(AppShadows.card(AppColors.dark()), isEmpty);
    expect(AppShadows.card(AppColors.light()), isNotEmpty);
  });

  test('the hero glow is stronger on dark', () {
    expect(AppShadows.hero(AppColors.dark()).first.color.a,
        greaterThan(AppShadows.hero(AppColors.light()).first.color.a));
  });
}
