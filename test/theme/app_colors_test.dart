import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';

void main() {
  test('light tokens match spec', () {
    final c = AppColors.light();
    expect(c.primary, const Color(0xFF5D3891));
    expect(c.income, const Color(0xFF16A34A));
    expect(c.expense, const Color(0xFFE5484D));
    expect(c.categoryPalette.length, 10);
  });

  test('dark tokens match spec', () {
    final c = AppColors.dark();
    expect(c.primary, const Color(0xFF9B7BD1));
    expect(c.background, const Color(0xFF0F0D14));
  });

  test('lerp interpolates between light and dark', () {
    final l = AppColors.light();
    final d = AppColors.dark();
    final mid = l.lerp(d, 0.5) as AppColors;
    expect(mid.primary, Color.lerp(l.primary, d.primary, 0.5));
  });
}
