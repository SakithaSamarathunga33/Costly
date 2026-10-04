import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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

  testWidgets('wrapped grid is five equal columns that fill the width',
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
    // Rows hold five cells at the same five x positions.
    expect(x('Cat0'), x('Cat5'));
    expect(x('Cat4'), x('Cat9'));
    expect(x('Cat0') < x('Cat1') && x('Cat1') < x('Cat2'), isTrue);
    // The last column sits near the right edge, not a cell-width short of it.
    expect(x('Cat4'), greaterThan(360 - 20 - 48));
    // A sixth cell starts a new row.
    expect(tester.getCenter(find.text('Cat5')).dy,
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
}
