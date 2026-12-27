import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_spacing.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/menu_choice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  // Menus fell back to Material's square, tinted grey default; every popup
  // now shares the app's surface, radius and hairline border.
  for (final (name, theme) in [
    ('dark', AppTheme.dark),
    ('light', AppTheme.light)
  ]) {
    test('$name menus use the app surface, a rounded border and no tint', () {
      final c = theme.extension<AppColors>()!;
      final menu = theme.popupMenuTheme;
      expect(menu.color, c.surface);
      expect(menu.surfaceTintColor, Colors.transparent);
      expect(menu.position, PopupMenuPosition.under);
      final shape = menu.shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(AppRadius.md));
      expect(shape.side.color, c.border);
    });
  }

  testWidgets('the current choice carries a check and reads as selected',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Center(
          child: PopupMenuButton<int>(
            itemBuilder: (context) => [
              menuChoice(context,
                  value: 0, label: 'This Month', selected: true),
              menuChoice(context,
                  value: 1, label: 'Last Month', selected: false),
            ],
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Symbols.check_rounded), findsOneWidget);
    final row = find.ancestor(
        of: find.byIcon(Symbols.check_rounded), matching: find.byType(Row));
    expect(find.descendant(of: row, matching: find.text('This Month')),
        findsOneWidget);
    expect(tester.getSemantics(find.text('This Month')),
        isSemantics(label: 'This Month', isSelected: true));
  });
}
