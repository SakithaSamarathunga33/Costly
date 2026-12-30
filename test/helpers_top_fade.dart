import 'package:expense_tracker/widgets/layout/top_fade.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// How much of the page is covered behind the clock, as painted: 0-1.
double fadeAlpha(WidgetTester tester) {
  final box = tester.widget<DecoratedBox>(find.descendant(
      of: find.byType(TopFade), matching: find.byKey(TopFade.shadeKey)));
  return ((box.decoration as BoxDecoration).gradient! as LinearGradient)
      .colors
      .first
      .a;
}
