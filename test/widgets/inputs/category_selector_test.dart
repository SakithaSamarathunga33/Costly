import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/category_selector.dart';

void main() {
  const food = CategoryOption(
      name: 'Food', iconKey: 'restaurant', colorValue: 0xFFFF9800);
  const gym = CategoryOption(
      name: 'Gym', iconKey: 'fitness_center', colorValue: 0xFF4CAF50, id: 'c1');

  testWidgets('tap selects, + New adds, long-press only fires for custom',
      (tester) async {
    String? selected;
    var added = false;
    CategoryOption? longPressed;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: CategorySelector(
          options: const [food, gym],
          selected: 'Food',
          onSelected: (n) => selected = n,
          onAddNew: () => added = true,
          onLongPressCustom: (o) => longPressed = o,
        ),
      ),
    ));
    await tester.tap(find.text('Gym'));
    expect(selected, 'Gym');
    await tester.tap(find.text('New'));
    expect(added, isTrue);
    await tester.longPress(find.text('Food'));
    expect(longPressed, isNull);
    await tester.longPress(find.text('Gym'));
    expect(longPressed?.id, 'c1');
  });

  testWidgets('wrapped grid is four equal columns that fill the width',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final options = [
      for (var i = 0; i < 11; i++)
        CategoryOption(
            name: 'Cat$i', iconKey: 'restaurant', colorValue: 0xFFFF9800),
    ];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: CategorySelector(
            wrap: true,
            options: options,
            selected: 'Cat0',
            onSelected: (_) {},
            onAddNew: () {},
          ),
        ),
      ),
    ));
    double x(String label) => tester.getCenter(find.text(label)).dx;
    // Rows hold four cells at the same four x positions.
    expect(x('Cat0'), x('Cat4'));
    expect(x('Cat3'), x('Cat7'));
    expect(x('Cat0') < x('Cat1') && x('Cat1') < x('Cat2'), isTrue);
    // The last column sits near the right edge, not a cell-width short of it.
    expect(x('Cat3'), greaterThan(360 - 20 - 48));
    // A fifth cell starts a new row.
    expect(tester.getCenter(find.text('Cat4')).dy,
        greaterThan(tester.getCenter(find.text('Cat0')).dy));
  });

  test('fromMap reads stored category maps', () {
    final o = CategoryOption.fromMap({
      'name': 'Gym',
      'icon': 'fitness_center',
      'color': 0xFF4CAF50,
      'id': 'c1'
    });
    expect(o.isCustom, isTrue);
    expect(o.name, 'Gym');
  });

  testWidgets('the picked grid tile pops and wears a check badge',
      (tester) async {
    Widget grid(String selected) => MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: CategorySelector(
              wrap: true,
              options: const [food, gym],
              selected: selected,
              onSelected: (_) {},
            ),
          ),
        );
    double badge(String name) => tester
        .widget<AnimatedOpacity>(find
            .ancestor(
                of: find.descendant(
                    of: find.ancestor(
                        of: find.text(name), matching: find.byType(Column)),
                    matching: find.byIcon(Symbols.check_rounded)),
                matching: find.byType(AnimatedOpacity))
            .first)
        .opacity;
    await tester.pumpWidget(grid('Food'));
    expect(badge('Food'), 1);
    expect(badge('Gym'), 0);

    await tester.pumpWidget(grid('Gym'));
    await tester.pump(const Duration(milliseconds: 100));
    final popped = tester
        .widgetList<Transform>(find.descendant(
            of: find.ancestor(
                of: find.text('Gym'), matching: find.byType(Column)),
            matching: find.byType(Transform)))
        .map((t) => t.transform.getMaxScaleOnAxis())
        .reduce((a, b) => a > b ? a : b);
    expect(popped, greaterThan(1.05));
    await tester.pumpAndSettle();
    expect(badge('Gym'), 1);
    expect(badge('Food'), 0);
  });

  testWidgets('a grid tile presses in under the finger', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: CategorySelector(
          wrap: true,
          options: const [food],
          selected: 'Food',
          onSelected: (_) {},
        ),
      ),
    ));
    double scale() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale).first).scale;
    expect(scale(), 1);
    final gesture =
        await tester.startGesture(tester.getCenter(find.text('Food')));
    await tester.pump();
    expect(scale(), 0.96);
    await gesture.up();
    await tester.pump();
    expect(scale(), 1);
  });
}
