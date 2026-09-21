import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_spacing.dart';

void main() {
  test('spacing steps follow the 4pt grid', () {
    expect(AppSpacing.md, 12);
    expect(AppRadius.lg, 24);
  });

  test('card shadow exists in both modes and is heavier on dark', () {
    final dark = AppShadows.card(Brightness.dark);
    final light = AppShadows.card(Brightness.light);
    expect(dark, isNotEmpty);
    expect(light, isNotEmpty);
    expect(dark.first.color.a, greaterThan(light.first.color.a));
  });
}
