import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/glass_bottom_nav.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('the active tab reveals its label, the rest stay icon-only',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
          body: Stack(
              children: [GlassBottomNav(currentIndex: 0, onSelect: (_) {})])),
    ));
    await tester.pump(const Duration(seconds: 1));

    expect(GlassBottomNav.tabs, hasLength(4));

    // Every label is in the tree; only the active one is given any width.
    double labelWidth(String label) => tester
        .getSize(find
            .ancestor(of: find.text(label), matching: find.byType(ClipRect))
            .first)
        .width;

    expect(labelWidth('Home'), greaterThan(0));
    for (final label in ['Activity', 'Analytics', 'Profile']) {
      expect(labelWidth(label), 0, reason: label);
    }

    expect(find.byIcon(Symbols.home_rounded), findsOneWidget);
    expect(find.byIcon(Symbols.receipt_long_rounded), findsOneWidget);
    expect(find.byIcon(Symbols.pie_chart_rounded), findsOneWidget);
    expect(find.byIcon(Symbols.person_rounded), findsOneWidget);
  });

  testWidgets('switching tabs slides the pill across', (tester) async {
    Widget host(int index) => MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
              body: Stack(children: [
            GlassBottomNav(currentIndex: index, onSelect: (_) {}),
          ])),
        );

    // The Text keeps its natural size; the clip around it is what opens up.
    double clipWidth(String label) => tester
        .getSize(find
            .ancestor(of: find.text(label), matching: find.byType(ClipRect))
            .first)
        .width;

    await tester.pumpWidget(host(0));
    await tester.pump(const Duration(seconds: 1));
    final start = tester.getRect(find.text('Home')).left;

    await tester.pumpWidget(host(2));
    // Mid-flight the new tab's label is still opening up.
    await tester.pump(const Duration(milliseconds: 200));
    final midWidth = clipWidth('Analytics');
    await tester.pump(const Duration(seconds: 1));
    final endWidth = clipWidth('Analytics');

    expect(tester.getRect(find.text('Analytics')).left, greaterThan(start));
    expect(midWidth, greaterThan(0));
    expect(midWidth, lessThan(endWidth));
    expect(clipWidth('Home'), 0);
  });

  testWidgets(
      'tapping an inactive tab reports its index, the active one does not',
      (tester) async {
    final picked = <int>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Stack(children: [
          GlassBottomNav(currentIndex: 0, onSelect: picked.add),
        ]),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.bySemanticsLabel('Analytics'));
    await tester.tap(find.bySemanticsLabel('Home'));

    expect(picked, [2]);
  });
}
