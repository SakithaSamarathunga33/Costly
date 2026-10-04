import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/search_field.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('typing reports changes; clear button empties the field',
      (tester) async {
    final controller = TextEditingController();
    final changes = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
          body: SearchField(
              controller: controller,
              hint: 'Search income',
              onChanged: changes.add)),
    ));
    expect(find.text('Search income'), findsOneWidget);
    expect(find.byIcon(Symbols.close_rounded), findsNothing);

    await tester.enterText(find.byType(TextField), 'coffee');
    await tester.pump();
    expect(changes.last, 'coffee');
    expect(find.byIcon(Symbols.close_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pump();
    expect(controller.text, '');
    expect(changes.last, '');
  });
}
