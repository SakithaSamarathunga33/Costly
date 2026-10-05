import 'package:flutter/material.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/app_button.dart';

void main() {
  testWidgets('tap fires onPressed', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
          body: AppButton(label: 'Save', onPressed: () => tapped = true)),
    ));
    await tester.tap(find.text('Save'));
    expect(tapped, isTrue);
  });

  testWidgets('loading state shows a spinner and disables tap', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
          body: AppButton(
              label: 'Save', loading: true, onPressed: () => tapped = true)),
    ));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(AppButton), warnIfMissed: false);
    expect(tapped, isFalse);
  });

  testWidgets('disabled outline button dims its label', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: Column(children: [
          AppButton(
              label: 'Off', variant: AppButtonVariant.outline, onPressed: null),
          AppButton(
              label: 'On', variant: AppButtonVariant.outline, onPressed: _noop),
        ]),
      ),
    ));
    final off = tester.widget<Text>(find.text('Off')).style!.color!;
    final on = tester.widget<Text>(find.text('On')).style!.color!;
    expect(off.a, lessThan(on.a));
  });
  BoxDecoration fill(WidgetTester tester) => tester
      .widgetList<DecoratedBox>(find.descendant(
          of: find.byType(AppButton), matching: find.byType(DecoratedBox)))
      .map((d) => d.decoration)
      .whereType<BoxDecoration>()
      .first;

  testWidgets('primary button is solid brand purple; disabled is neutral',
      (tester) async {
    Future<void> pump(VoidCallback? onPressed) =>
        tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: AppButton(label: 'Save', onPressed: onPressed)),
        ));
    await pump(() {});
    expect(fill(tester).gradient, isNull);
    expect(fill(tester).color, AppColors.light().primary);
    await pump(null);
    expect(fill(tester).color, AppColors.light().surfaceVariant);
  });
}

void _noop() {}
