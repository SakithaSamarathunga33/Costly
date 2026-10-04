import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';

double _ratio(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  for (final entry
      in {'light': AppColors.light(), 'dark': AppColors.dark()}.entries) {
    final c = entry.value;
    final name = entry.key;
    test('$name: text and money tokens reach WCAG AA on their surfaces', () {
      for (final bg in [c.background, c.surface]) {
        expect(_ratio(c.textPrimary, bg), greaterThanOrEqualTo(4.5),
            reason: 'textPrimary');
        expect(_ratio(c.textSecondary, bg), greaterThanOrEqualTo(4.5),
            reason: 'textSecondary');
        expect(_ratio(c.income, bg), greaterThanOrEqualTo(4.5),
            reason: 'income');
        expect(_ratio(c.expense, bg), greaterThanOrEqualTo(4.5),
            reason: 'expense');
        // `primary` is a fill (gradients, bars, pills); `lavender` is the ink
        // the brand is allowed to be as text or a glyph.
        expect(_ratio(c.lavender, bg), greaterThanOrEqualTo(4.5),
            reason: 'lavender');
        expect(_ratio(c.warningInk, bg), greaterThanOrEqualTo(4.5),
            reason: 'warningInk');
      }
      expect(_ratio(c.onPrimary, c.primary), greaterThanOrEqualTo(4.5),
          reason: 'onPrimary');
      expect(_ratio(c.lavender, c.primaryContainer), greaterThanOrEqualTo(4.5),
          reason: 'lavender on container');
      expect(_ratio(c.gold, c.background), greaterThanOrEqualTo(4.5),
          reason: 'gold');
    });

    test('$name: white text on the brand gradient and placeholders reach AA',
        () {
      for (final stop in [c.primaryDeep, c.primary, c.primaryGradientEnd]) {
        expect(_ratio(c.onPrimary, stop), greaterThanOrEqualTo(4.5),
            reason: 'white on gradient stop $stop');
      }
      // Hint text sits on the input's fill, which is surfaceVariant.
      expect(_ratio(c.placeholder, c.surfaceVariant), greaterThanOrEqualTo(4.5),
          reason: 'placeholder on field fill');
      expect(_ratio(c.placeholder, c.surface), greaterThanOrEqualTo(4.5));
      expect(_ratio(c.unselectedGlyph, c.surface), greaterThanOrEqualTo(3.0),
          reason: 'unselected selection glyph');
    });

    test('$name: component outlines reach 3:1', () {
      expect(_ratio(c.borderStrong, c.surface), greaterThanOrEqualTo(3.0));
      expect(_ratio(c.borderStrong, c.background), greaterThanOrEqualTo(3.0));
    });
  }
}
