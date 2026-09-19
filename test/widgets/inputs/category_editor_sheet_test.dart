import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/constants.dart';
import 'package:expense_tracker/widgets/inputs/category_editor_sheet.dart';

void main() {
  Future<void> openSheet(WidgetTester tester, void Function(CategoryEditorResult?) onDone,
      {String initialName = ''}) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => onDone(await showCategoryEditorSheet(context, initialName: initialName)),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('submit is disabled until a name is entered, then returns the result', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    CategoryEditorResult? result;
    await openSheet(tester, (r) => result = r);
    expect(find.text('New Category'), findsOneWidget);
    await tester.tap(find.text('Add Category'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('New Category'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  Pets  ');
    await tester.pump();
    await tester.tap(find.text('Add Category'));
    await tester.pumpAndSettle();
    expect(result!.name, 'Pets');
    expect(result!.colorValue, kColorPool.first);
    expect(result!.iconKey, 'restaurant');
  });
}
