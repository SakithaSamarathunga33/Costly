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
