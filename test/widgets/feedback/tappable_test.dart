import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/app_button.dart';
import 'package:expense_tracker/widgets/feedback/app_fab.dart';
import 'package:expense_tracker/widgets/feedback/tappable.dart';
import 'package:expense_tracker/widgets/glass_bottom_nav.dart';
import 'package:expense_tracker/widgets/inputs/category_selector.dart';
import 'package:expense_tracker/widgets/layout/app_top_bar.dart';

Widget _host(Widget child) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  testWidgets('Tappable exposes tap to assistive tech and is 48dp',
      (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(_host(Tappable(
      label: 'Open',
      onTap: () => taps++,
      child: const SizedBox(width: 20, height: 20),
    )));

    final node = tester.getSemantics(find.byType(Tappable));
    expect(node.label, 'Open');
    // The visual is 20dp; the hit area is not.
    final size = tester.getSize(find.byType(Tappable));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));

    tester.semantics.tap(find.semantics.byLabel('Open'));
    await tester.pump();
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('Tappable takes focus and activates with Enter and Space',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(_host(Tappable(
      label: 'Go',
      onTap: () => taps++,
      child: const Text('Go'),
    )));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(taps, 2);
  });

  testWidgets('a disabled Tappable is announced as disabled', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(const Tappable(
      label: 'Off',
      onTap: null,
      child: Text('Off'),
    )));
    expect(tester.getSemantics(find.byType(Tappable)),
        isSemantics(label: 'Off', isButton: true, isEnabled: false));
    handle.dispose();
  });

  testWidgets('shared controls answer SemanticsAction.tap', (tester) async {
    final handle = tester.ensureSemantics();
    final hits = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Stack(children: [
          Column(children: [
            AppButton(label: 'Save', onPressed: () => hits.add('button')),
            PillButton(label: 'Edit', onPressed: () => hits.add('pill')),
            CircleIconButton(
                icon: Icons.add, label: 'Add', onTap: () => hits.add('circle')),
            AppFab(label: 'New', onPressed: () => hits.add('fab')),
            SizedBox(
              height: 90,
              width: 300,
              child: CategorySelector(
                options: const [
                  CategoryOption(
                      name: 'Food',
                      iconKey: 'restaurant',
                      colorValue: 0xFFC4B5FD),
                ],
                selected: null,
                onSelected: (n) => hits.add('cat $n'),
              ),
            ),
          ]),
          GlassBottomNav(currentIndex: 0, onSelect: (i) => hits.add('tab $i')),
        ]),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));

    for (final label in ['Save', 'Edit', 'Add', 'New', 'Food', 'Activity']) {
      tester.semantics.tap(find.semantics.byLabel(label));
    }
    await tester.pump();
    expect(hits, ['button', 'pill', 'circle', 'fab', 'cat Food', 'tab 1']);
    handle.dispose();
  });

  testWidgets('nav tabs are at least 48dp and the bar is width-capped',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
          body: Stack(
              children: [GlassBottomNav(currentIndex: 0, onSelect: (_) {})])),
    ));
    await tester.pump(const Duration(seconds: 1));
    for (final t in tester.widgetList<Tappable>(find.byType(Tappable))) {
      expect(t.minSize, greaterThanOrEqualTo(48));
    }
    final bar = tester.getRect(find.byType(LayoutBuilder).first);
    expect(bar.width, lessThanOrEqualTo(420));
    expect(bar.center.dx, closeTo(700, 1));
  });
}
