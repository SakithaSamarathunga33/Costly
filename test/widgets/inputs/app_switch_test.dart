import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/app_switch.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<bool>> pump(WidgetTester tester, {bool value = false}) async {
    final changes = <bool>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Center(
          child: AppSwitch(
              value: value, label: 'Daily reminder', onChanged: changes.add),
        ),
      ),
    ));
    return changes;
  }

  testWidgets('announces its name and state', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, value: true);
    expect(
      tester.getSemantics(find.byType(AppSwitch)),
      matchesSemantics(
        label: 'Daily reminder',
        hasToggledState: true,
        isToggled: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('a tap flips it', (tester) async {
    final changes = await pump(tester);
    await tester.tap(find.byType(AppSwitch));
    expect(changes, [true]);
  });

  testWidgets('keyboard focus and Space flip it', (tester) async {
    final changes = await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(changes, [true]);
  });
}
