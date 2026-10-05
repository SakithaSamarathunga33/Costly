import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/quick_action_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget button) =>
      tester.pumpWidget(MaterialApp(
          theme: AppTheme.light, home: Scaffold(body: Center(child: button))));

  Color tileFill(WidgetTester tester) => (tester
          .widgetList<Container>(find.descendant(
              of: find.byType(QuickActionButton),
              matching: find.byType(Container)))
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .first)
      .color!;

  testWidgets('the filled action is solid brand purple with a white glyph',
      (tester) async {
    await pump(
        tester,
        QuickActionButton(
            icon: Symbols.remove_rounded,
            label: 'Expense',
            filled: true,
            onTap: () {}));
    final c = AppColors.light();
    expect(tileFill(tester), c.primary);
    expect(tester.widget<Icon>(find.byIcon(Symbols.remove_rounded)).color,
        c.onPrimary);
  });

  testWidgets('an action with no tone is neutral, not purple', (tester) async {
    await pump(
        tester,
        QuickActionButton(
            icon: Symbols.adjust_rounded, label: 'Budget', onTap: () {}));
    expect(tester.widget<Icon>(find.byIcon(Symbols.adjust_rounded)).color,
        AppColors.light().textPrimary);
  });
}
