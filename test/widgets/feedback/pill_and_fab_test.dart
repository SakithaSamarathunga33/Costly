import 'package:flutter/material.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/app_button.dart';
import 'package:expense_tracker/widgets/feedback/app_fab.dart';

Widget _host(Widget child) => MaterialApp(
    theme: AppTheme.light, home: Scaffold(body: Center(child: child)));

void main() {
  testWidgets('PillButton keeps a compact look but has a 48dp tap area',
      (tester) async {
    var taps = 0;
    await tester
        .pumpWidget(_host(PillButton(label: '+ Add', onPressed: () => taps++)));
    final box = tester.getRect(find.byType(PillButton));
    expect(box.height, greaterThanOrEqualTo(48));
    // A tap in the transparent margin above the visible pill still counts.
    await tester.tapAt(Offset(box.center.dx, box.top + 2));
    expect(taps, 1);
    await tester.tap(find.text('+ Add'));
    expect(taps, 2);
  });

  testWidgets('AppFab announces its label and taps through', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
        _host(AppFab(label: 'Add debt or loan', onPressed: () => taps++)));
    expect(find.bySemanticsLabel('Add debt or loan'), findsOneWidget);
    expect(tester.getSize(find.byType(AppFab)).shortestSide,
        greaterThanOrEqualTo(48));
    await tester.tap(find.byType(AppFab));
    expect(taps, 1);
    semantics.dispose();
  });

  testWidgets('AppFab is a solid brand-purple circle', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: AppFab(label: 'Add', onPressed: () {})),
    ));
    final box = tester
        .widgetList<Container>(find.descendant(
            of: find.byType(AppFab), matching: find.byType(Container)))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((d) => d.shape == BoxShape.circle);
    expect(box.gradient, isNull);
    expect(box.color, AppColors.light().primary);
  });
}
