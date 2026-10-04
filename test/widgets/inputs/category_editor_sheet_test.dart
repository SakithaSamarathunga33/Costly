import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/constants.dart';
import 'package:expense_tracker/widgets/category_icon_picker_grid.dart';
import 'package:expense_tracker/widgets/inputs/category_editor_sheet.dart';

void main() {
  Future<void> openSheet(
      WidgetTester tester, void Function(CategoryEditorResult?) onDone,
      {String initialName = ''}) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => onDone(await showCategoryEditorSheet(context,
                initialName: initialName)),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'submit is disabled until a name is entered, then returns the result',
      (tester) async {
    CategoryEditorResult? result;
    await openSheet(tester, (r) => result = r);
    expect(find.text('New category'), findsOneWidget);
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('New category'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  Pets  ');
    await tester.pump();
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    expect(result!.name, 'Pets');
    expect(result!.colorValue, kColorPool.first);
    expect(result!.iconKey, 'restaurant');
  });

  testWidgets('icon tiles fill their square cell instead of hugging the glyph',
      (tester) async {
    await openSheet(tester, (_) {});
    final tile = tester.getSize(find
        .descendant(
            of: find.byType(CategoryIconPickerGrid),
            matching: find.byType(AnimatedContainer))
        .at(1));
    expect(tile.height, greaterThan(40));
    expect(tile.height, closeTo(tile.width, 1));
  });

  testWidgets('swatches show the stored vivid colour, not the darker ink',
      (tester) async {
    await openSheet(tester, (_) {});
    final swatches = tester
        .widgetList<Container>(find.byWidgetPredicate((w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).shape == BoxShape.circle))
        .map((c) => (c.decoration as BoxDecoration).color)
        .take(kColorPool.length) // the custom-colour bubble follows
        .toList();
    expect(swatches, [for (final v in kColorPool) Color(v)]);
  });

  testWidgets('the rainbow bubble opens the picker and saves its colour',
      (tester) async {
    CategoryEditorResult? result;
    await openSheet(tester, (r) => result = r, initialName: 'Coffee');
    await tester.tap(find.bySemanticsLabel('Custom colour'));
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.byKey(const ValueKey('hue-bar')));
    await tester.tapAt(Offset(bar.left + bar.width / 3, bar.center.dy));
    await tester.tap(find.text('Use colour'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('^Custom colour')), findsOneWidget);
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    expect(kColorPool, isNot(contains(result!.colorValue)));
    expect(HSVColor.fromColor(Color(result!.colorValue)).hue, closeTo(120, 4));
  });
}
