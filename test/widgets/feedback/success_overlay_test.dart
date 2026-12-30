import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/success_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Home with an "Open" button that pushes a sheet; the sheet's Save shows the
/// overlay and, as it leaves, takes the sheet away underneath with [result].
Widget _app(
    {required ValueChanged<Object?> onSheetClosed, bool still = false}) {
  return MaterialApp(
    theme: AppTheme.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: child!,
    ),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async {
              final r = await Navigator.of(context).push<Object?>(
                MaterialPageRoute(
                  builder: (sheet) => Scaffold(
                    body: Center(
                      child: TextButton(
                        onPressed: () {
                          final route = ModalRoute.of(sheet)!;
                          showSuccessOverlay(
                            sheet,
                            message: 'Expense added',
                            amount: 1250,
                            currencySymbol: 'Rs',
                            caption: 'Food · Today',
                            beforeExit: () =>
                                route.navigator!.removeRoute(route, 'saved'),
                          );
                        },
                        child: const Text('Save on sheet'),
                      ),
                    ),
                  ),
                ),
              );
              onSheetClosed(r);
            },
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
}

double _opacityAbove(WidgetTester tester, String text) => tester
    .widget<FadeTransition>(find
        .ancestor(of: find.text(text), matching: find.byType(FadeTransition))
        .first)
    .opacity
    .value;

void main() {
  testWidgets('the words follow the check in, after it starts drawing',
      (tester) async {
    await tester.pumpWidget(_app(onSheetClosed: (_) {}));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save on sheet'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_opacityAbove(tester, 'Expense added'), 0);
    await tester.pump(const Duration(milliseconds: 600));
    expect(_opacityAbove(tester, 'Expense added'), 1);
    expect(_opacityAbove(tester, 'Food · Today'), 1);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('the sheet leaves under the card and never shows again',
      (tester) async {
    Object? closed = 'not yet';
    await tester.pumpWidget(_app(onSheetClosed: (r) => closed = r));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save on sheet'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    // Let the card finish coming in before its time is up.
    // Past the card's 1.4s, with room to spare.
    await tester.pump(const Duration(milliseconds: 300));
    expect(closed, 'saved');
    expect(find.text('Save on sheet'), findsNothing);
    // The card fades out over Home, not over the sheet.
    expect(find.text('Expense added'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Expense added'), findsNothing);
    expect(find.text('Save on sheet'), findsNothing);
  });

  testWidgets('under reduced motion everything shows at once', (tester) async {
    await tester.pumpWidget(_app(onSheetClosed: (_) {}, still: true));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save on sheet'));
    await tester.pump();
    // Past the route's own 150ms fade; nothing of the card's waits.
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.text('Expense added'), findsOneWidget);
    expect(
        find.ancestor(
            of: find.text('Expense added'),
            matching: find.byWidgetPredicate(
                (w) => w is FadeTransition && w.opacity.value < 1)),
        findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('its words are not drawn in the no-Material fallback style',
      (tester) async {
    await tester.pumpWidget(_app(onSheetClosed: (_) {}));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save on sheet'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    for (final text in ['Expense added', 'Food · Today']) {
      final rich = tester.widget<RichText>(find.descendant(
          of: find.text(text), matching: find.byType(RichText)));
      expect(rich.text.style?.decoration, isNot(TextDecoration.underline),
          reason: text);
    }
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });
}
