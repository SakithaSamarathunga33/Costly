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
      // The focus ring is a foreground decoration; the fill is behind.
      .where((d) => d.position == DecorationPosition.background)
      .map((d) => d.decoration)
      .whereType<BoxDecoration>()
      .first;

  testWidgets('primary button is solid brand purple; disabled is neutral',
      (tester) async {
    Future<void> pump(VoidCallback? onPressed) => tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: AppButton(label: 'Save', onPressed: onPressed)),
        ));
    await pump(() {});
    expect(fill(tester).gradient, isNull);
    expect(fill(tester).color, AppColors.light().primary);
    await pump(null);
    expect(fill(tester).color, AppColors.light().surfaceVariant);
  });

  Widget host(String label, {bool loading = false}) => MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
            body: AppButton(label: label, loading: loading, onPressed: _noop)),
      );

  testWidgets('presses in while held, back out on release', (tester) async {
    await tester.pumpWidget(host('Save'));
    double scale() => tester
        .widget<AnimatedScale>(find.descendant(
            of: find.byType(AppButton), matching: find.byType(AnimatedScale)))
        .scale;
    final g = await tester.startGesture(tester.getCenter(find.text('Save')));
    await tester.pump();
    expect(scale(), 0.97);
    await g.up();
    await tester.pump();
    expect(scale(), 1);
  });

  testWidgets('a new label or the spinner cross-fades in place',
      (tester) async {
    await tester.pumpWidget(host('Next'));
    await tester.pumpWidget(host('Save expense'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Save expense'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Next'), findsNothing);

    await tester.pumpWidget(host('Save expense', loading: true));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Save expense'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Save expense'), findsNothing);
  });

  testWidgets('keyboard focus draws a ring outside the fill', (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic);
    await tester.pumpWidget(host('Save'));
    Iterable<BoxBorder> rings() => tester
        .widgetList<DecoratedBox>(find.descendant(
            of: find.byType(AppButton), matching: find.byType(DecoratedBox)))
        .where((d) => d.position == DecorationPosition.foreground)
        .map((d) => (d.decoration as BoxDecoration).border)
        .whereType<BoxBorder>();
    expect(rings(), isEmpty);
    Focus.of(tester.element(find.text('Save'))).requestFocus();
    await tester.pump();
    expect(rings(), hasLength(1));
  });
}

void _noop() {}
