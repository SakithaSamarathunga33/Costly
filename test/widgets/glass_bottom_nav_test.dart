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

  testWidgets('at 2x text on a 360dp phone every tab fits and is hittable',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final picked = <int>[];
    for (var active = 0; active < 4; active++) {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Stack(children: [
            GlassBottomNav(currentIndex: active, onSelect: picked.add),
          ]),
        ),
      ));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: 'tab $active');
      // Everything stays inside the bar: nothing is pushed off the screen.
      for (final icon in [
        Symbols.home_rounded,
        Symbols.receipt_long_rounded,
        Symbols.pie_chart_rounded,
        Symbols.person_rounded,
      ]) {
        final r = tester.getRect(find.byIcon(icon));
        expect(r.left, greaterThanOrEqualTo(18));
        expect(r.right, lessThanOrEqualTo(342));
      }
      // The active label is clipped to the bar too.
      final label = GlassBottomNav.tabs[active].label;
      expect(tester.getRect(find.text(label)).right, lessThanOrEqualTo(342));
    }
    // Profile is active in the last pass; Home must still be reachable.
    await tester.tap(find.byIcon(Symbols.home_rounded));
    expect(picked, [0]);
  });

  testWidgets('the active tab stays enabled and selected for assistive tech',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Stack(children: [
          GlassBottomNav(currentIndex: 1, onSelect: (_) {}),
        ]),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    final node = tester.getSemantics(find.bySemanticsLabel('Activity'));
    expect(node, isSemantics(isSelected: true, isEnabled: true));
    expect(find.bySemanticsLabel('Main navigation'), findsOneWidget);
    handle.dispose();
  });
}
