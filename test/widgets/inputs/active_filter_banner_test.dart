import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/active_filter_banner.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('shows the label and clears on tap of the close control',
      (tester) async {
    var cleared = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
          body: ActiveFilterBanner(
              label: '#groceries', onClear: () => cleared = true)),
    ));
    expect(find.text('#groceries'), findsOneWidget);
    final hit = tester.getSize(find
        .ancestor(
            of: find.byIcon(Symbols.close_rounded),
            matching: find.byType(GestureDetector))
        .first);
    expect(hit.width, greaterThanOrEqualTo(44));
    expect(hit.height, greaterThanOrEqualTo(44));
    await tester.tap(find.byIcon(Symbols.close_rounded));
    expect(cleared, isTrue);
  });

  testWidgets(
      'an untinted banner uses the brand container so its text reads AA',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
          body: ActiveFilterBanner(label: '#groceries', onClear: () {})),
    ));
    final box = tester
        .widgetList<Container>(find.ancestor(
            of: find.text('#groceries'), matching: find.byType(Container)))
        .first
        .decoration! as BoxDecoration;
    expect(box.color, AppColors.light().primaryContainer);
  });
}
