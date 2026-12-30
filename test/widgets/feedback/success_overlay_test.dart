import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:expense_tracker/widgets/feedback/success_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// How many times the overlay took the sheet away; it must be once.
var _exits = 0;

/// Home with an "Open" button that pushes a sheet; the sheet's Save shows the
/// overlay and, as it leaves, takes the sheet away underneath with [result].
Widget _app(
    {required ValueChanged<Object?> onSheetClosed,
    bool still = false,
    bool dark = false,
    MoneyType type = MoneyType.neutral,
    Rect? carryFrom,
    Widget? leading,
    double textScale = 1,
    bool screenReader = false,
    double amount = 1250,
    String caption = 'Food · Today'}) {
  return MaterialApp(
    theme: dark ? AppTheme.dark : AppTheme.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
          disableAnimations: still,
          accessibleNavigation: screenReader,
          textScaler: TextScaler.linear(textScale)),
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
                            amount: amount,
                            currencySymbol: 'Rs',
                            caption: caption,
                            type: type,
                            carryFrom: carryFrom,
                            leading: leading,
                            beforeExit: () {
                              _exits++;
                              route.navigator!.removeRoute(route, 'saved');
                            },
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

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save on sheet'));
    await tester.pump();
  }

  testWidgets('the amount is signed and in its money colour', (tester) async {
    for (final (type, sign, dark) in [
      (MoneyType.expense, '− ', false),
      (MoneyType.income, '+ ', true),
    ]) {
      await tester
          .pumpWidget(_app(onSheetClosed: (_) {}, type: type, dark: dark));
      await save(tester);
      await tester.pump(const Duration(milliseconds: 700));
      final text = tester.widget<Text>(find.text('${sign}Rs 1,250'));
      final colors =
          (dark ? AppTheme.dark : AppTheme.light).extension<AppColors>()!;
      expect(text.style?.color,
          type == MoneyType.income ? colors.income : colors.expense);
      await tester.pumpAndSettle(const Duration(seconds: 2));
    }
  });

  testWidgets('the amount is carried from where the pill showed it',
      (tester) async {
    const from = Rect.fromLTWH(20, 40, 90, 20);
    await tester.pumpWidget(
        _app(onSheetClosed: (_) {}, type: MoneyType.expense, carryFrom: from));
    await save(tester);
    // One frame to measure where it lands, then it starts at the pill.
    await tester.pump();
    await tester.pump();
    final amount = find.text('− Rs 1,250');
    final start = tester.getRect(amount);
    expect((start.left - from.left).abs(), lessThan(12));
    expect((start.top - from.top).abs(), lessThan(12));
    expect(start.height, lessThan(from.height * 1.4));
    await tester.pump(const Duration(milliseconds: 400));
    final end = tester.getRect(amount);
    expect(end.height, greaterThan(start.height * 1.5));
    expect(end.center.dx, closeTo(400, 1));
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('under reduced motion a carried amount never moves',
      (tester) async {
    await tester.pumpWidget(_app(
        onSheetClosed: (_) {},
        still: true,
        type: MoneyType.expense,
        carryFrom: const Rect.fromLTWH(20, 40, 90, 20)));
    await save(tester);
    await tester.pump(const Duration(milliseconds: 16));
    final amount = find.text('− Rs 1,250');
    final first = tester.getRect(amount);
    expect(first.center.dx, closeTo(400, 1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getRect(amount), first);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('what was saved sits in a pill with its icon, read as one label',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app(
        onSheetClosed: (_) {},
        type: MoneyType.expense,
        leading: const SizedBox(key: Key('icon'), width: 32, height: 32)));
    await save(tester);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const Key('icon')), findsOneWidget);
    expect(find.text('Food · Today'), findsOneWidget);
    expect(find.bySemanticsLabel('Expense added, Rs 1,250, Food, Today'),
        findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    semantics.dispose();
  });

  testWidgets('leaving, it sinks into the page as it fades', (tester) async {
    await tester.pumpWidget(_app(onSheetClosed: (_) {}));
    await save(tester);
    // Past the 1.4s (in steps: a single long pump starts the exit late).
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 420));
    await tester.pump(const Duration(milliseconds: 100));
    final scale = tester
        .widget<ScaleTransition>(find
            .ancestor(
                of: find.text('Expense added'),
                matching: find.byType(ScaleTransition))
            .first)
        .scale
        .value;
    expect(scale, lessThan(1));
    expect(scale, greaterThanOrEqualTo(0.96));
    expect(
        find.ancestor(
            of: find.text('Expense added'),
            matching: find.byWidgetPredicate(
                (w) => w is FadeTransition && w.opacity.value < 1)),
        findsWidgets);
    await tester.pumpAndSettle();
    expect(find.text('Expense added'), findsNothing);
  });

  testWidgets('under reduced motion it only fades out', (tester) async {
    await tester.pumpWidget(_app(onSheetClosed: (_) {}, still: true));
    await save(tester);
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 420));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Expense added'), findsOneWidget);
    expect(
        find.ancestor(
            of: find.text('Expense added'),
            matching: find.byType(ScaleTransition)),
        findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('at 2x text it fits a small phone, upright or on its side',
      (tester) async {
    for (final size in const [Size(360, 640), Size(640, 360)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(_app(
          onSheetClosed: (_) {},
          type: MoneyType.expense,
          textScale: 2,
          amount: 123456789.5,
          caption: 'Entertainment · Yesterday · My savings wallet',
          leading: const SizedBox(width: 32, height: 32)));
      await save(tester);
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull, reason: '$size');
      expect(find.text('Entertainment · Yesterday · My savings wallet'),
          findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 2));
    }
    await tester.binding.setSurfaceSize(null);
  });

  group('closing early', () {
    setUp(() => _exits = 0);

    /// Opens the sheet, saves, and lets the overlay settle in.
    Future<List<Object?>> saveAndWait(WidgetTester tester,
        {bool still = false, bool screenReader = false}) async {
      final closed = <Object?>[];
      await tester.pumpWidget(_app(
          onSheetClosed: closed.add, still: still, screenReader: screenReader));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save on sheet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Expense added'), findsOneWidget);
      return closed;
    }

    /// Fails if the sheet shows again in any frame until the overlay is gone.
    Future<void> settleWithoutSheet(WidgetTester tester) async {
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 20));
        expect(find.text('Save on sheet'), findsNothing);
      }
      await tester.pumpAndSettle();
      expect(find.text('Expense added'), findsNothing);
      expect(find.text('Open'), findsOneWidget);
    }

    testWidgets('a tap closes it at once, taking the sheet away once',
        (tester) async {
      final closed = await saveAndWait(tester);
      await tester.tap(find.text('Expense added'));
      await tester.pump();
      expect(closed, ['saved']);
      expect(_exits, 1);
      await settleWithoutSheet(tester);
      // Its own timer later does nothing more.
      await tester.pump(const Duration(seconds: 2));
      expect(closed, ['saved']);
      expect(_exits, 1);
    });

    testWidgets('Back closes it too, and a second Back does not run it twice',
        (tester) async {
      final closed = await saveAndWait(tester);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(closed, ['saved']);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(_exits, 1);
      await settleWithoutSheet(tester);
      expect(closed, ['saved']);
    });

    testWidgets('a tap right after Save waits until it has been seen',
        (tester) async {
      final closed = <Object?>[];
      await tester.pumpWidget(_app(onSheetClosed: closed.add));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save on sheet'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // The second tap of a double tap on Save.
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 200));
      expect(closed, isEmpty);
      expect(find.text('Expense added'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 250));
      expect(closed, ['saved']);
      await settleWithoutSheet(tester);
    });

    testWidgets('with a screen reader its tap action closes the 4s hold',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final closed = await saveAndWait(tester, screenReader: true);
      final label = find.bySemanticsLabel(RegExp('^Expense added'));
      final node = tester.getSemantics(label);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      // Still held well past the usual 1.4s.
      await tester.pump(const Duration(seconds: 1));
      expect(closed, isEmpty);
      tester.semantics.tap(find.semantics.byLabel(RegExp('^Expense added')));
      await tester.pump();
      expect(closed, ['saved']);
      await settleWithoutSheet(tester);
      semantics.dispose();
    });

    testWidgets('under reduced motion a tap closes it with only a fade',
        (tester) async {
      final closed = await saveAndWait(tester, still: true);
      await tester.tap(find.text('Expense added'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(closed, ['saved']);
      expect(
          find.ancestor(
              of: find.text('Expense added'),
              matching: find.byType(ScaleTransition)),
          findsNothing);
      await settleWithoutSheet(tester);
    });
  });
}
