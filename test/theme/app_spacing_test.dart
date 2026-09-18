import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_spacing.dart';

void main() {
  test('spacing steps follow the 4pt grid', () {
    expect(AppSpacing.md, 12);
    expect(AppRadius.lg, 24);
  });

  test('dark mode has no card shadow, light mode does', () {
    expect(AppShadows.card(Brightness.dark), isEmpty);
    expect(AppShadows.card(Brightness.light), isNotEmpty);
  });
}
