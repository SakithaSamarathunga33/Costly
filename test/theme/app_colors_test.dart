import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';

void main() {
  test('light tokens are the cool neutrals, not the warm-paper set', () {
    final c = AppColors.light();
    expect(c.primary, const Color(0xFF6C43A8));
    expect(c.background, const Color(0xFFF7F6FA));
    expect(c.surface, const Color(0xFFFFFFFF));
    expect(c.surfaceVariant, const Color(0xFFF1EFF6));
    expect(c.border, const Color(0xFFE7E4EF));
    expect(c.textPrimary, const Color(0xFF1B1922));
    // The brand purple reads as ink on a light surface.
    expect(c.lavender, c.primary);
    expect(c.categoryPalette.length, 10);
  });

  test('light neutrals lean cool, never warm', () {
    final c = AppColors.light();
    // Blue channel at or above red keeps the greys off brown.
    for (final s in [c.background, c.surfaceVariant, c.border, c.textPrimary]) {
      expect(s.b, greaterThanOrEqualTo(s.r), reason: '$s is warm');
    }
  });

  test('dark tokens match the lumen-ui Midnight spec', () {
    final c = AppColors.dark();
    expect(c.primary, const Color(0xFF6C43A8));
    expect(c.background, const Color(0xFF0B0B14));
    expect(c.surface, const Color(0xFF14141F));
    expect(c.surfaceVariant, const Color(0xFF1C1C2B));
    expect(c.border, const Color(0xFF25253A));
    expect(c.textPrimary, const Color(0xFFF5F3FF));
    // Midnight swaps in violet-300 as the readable brand ink.
    expect(c.lavender, const Color(0xFFC4B5FD));
    expect(c.gold, const Color(0xFFFBBF24));
    expect(c.income, const Color(0xFF34D399));
  });

  test('the brand gradient runs deep -> primary -> light in both themes', () {
    for (final c in [AppColors.light(), AppColors.dark()]) {
      expect(
          c.gradient.colors, [c.primaryDeep, c.primary, c.primaryGradientEnd]);
    }
  });

  test('budget tone crosses to gold at 80% and red at 100%', () {
    final c = AppColors.dark();
    expect(c.budgetTone(0.79), c.primary);
    expect(c.budgetTone(0.8), c.gold);
    expect(c.budgetTone(1.0), c.danger);
    expect(c.budgetTone(1.4), c.danger);
  });

  test('lerp interpolates between light and dark', () {
    final l = AppColors.light();
    final d = AppColors.dark();
    final mid = l.lerp(d, 0.5);
    expect(mid.background, Color.lerp(l.background, d.background, 0.5));
  });
}
