import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/utils/constants.dart';

void main() {
  test('light tokens are the cool neutrals, not the warm-paper set', () {
    final c = AppColors.light();
    expect(c.primary, const Color(0xFF7046B8));
    expect(c.background, const Color(0xFFF7F6FA));
    expect(c.surface, const Color(0xFFFFFFFF));
    expect(c.surfaceVariant, const Color(0xFFF1EFF6));
    expect(c.border, const Color(0xFFE7E4EF));
    expect(c.textPrimary, const Color(0xFF1B1922));
    // The brand purple reads as ink on a light surface.
    expect(c.lavender, c.primary);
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
    expect(c.primary, const Color(0xFF7046B8));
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

  test('light category tones darken but keep their saturation', () {
    final c = AppColors.light();
    for (final v in kColorPool) {
      final stored = HSLColor.fromColor(Color(v));
      final tone = HSLColor.fromColor(c.categoryTone(Color(v)));
      expect(tone.lightness, lessThan(stored.lightness));
      // Black mixing greyed orange into brown; only lightness may move.
      expect(tone.saturation, closeTo(stored.saturation, 0.02),
          reason: Color(v).toString());
    }
  });

  test('the old pastel tones of saved custom categories render vivid', () {
    final c = AppColors.dark();
    expect(c.categoryTone(const Color(0xFFC4B5FD)), const Color(0xFFC084FC));
    expect(c.categoryTone(const Color(0xFFA78BFA)), const Color(0xFFFB923C));
    expect(c.categoryTone(const Color(0xFF9893B3)), const Color(0xFF94A3B8));
    // Tones that were already vivid are kept.
    expect(c.categoryTone(const Color(0xFFFBBF24)), const Color(0xFFFBBF24));
  });

  test('the colour pool is nine distinct vivid hues plus one neutral', () {
    final hsl = [for (final v in kColorPool) HSLColor.fromColor(Color(v))];
    final vivid = hsl.where((h) => h.saturation > 0.6).toList();
    expect(vivid, hasLength(9));
    expect({for (final h in vivid) h.hue.round() ~/ 10}, hasLength(9));
  });

  test('expenses are a soft red, separate from the over-budget red', () {
    final l = AppColors.light(), d = AppColors.dark();
    expect(l.expense, const Color(0xFFB93A43));
    expect(d.expense, const Color(0xFFFF8A8F));
    expect(l.income, const Color(0xFF13775C));
    expect(l.primaryContainer, const Color(0xFFEEE7F8));
    expect(l.expense, isNot(l.danger));
    expect(d.expense, isNot(d.danger));
  });

  test('the wash gradient runs from the card to the brand tint', () {
    expect(AppColors.light().washGradient.colors,
        const [Color(0xFFFFFFFF), Color(0xFFEEE7F8)]);
    final d = AppColors.dark();
    expect(d.washGradient.colors, [d.surface, const Color(0xFF2A2140)]);
  });
}
