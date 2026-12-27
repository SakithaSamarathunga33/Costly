import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/moon_budget.dart';
import 'package:expense_tracker/widgets/layout/moon_sky.dart';
import 'package:expense_tracker/widgets/money/moon_hero.dart';
import 'package:expense_tracker/widgets/money/where_it_went.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Whether the sky asks for another frame in the next moment. At rest it is
/// stepped by a timer, so there is no ticker to look for.
Future<bool> draws(WidgetTester tester) async {
  await tester.pump();
  await (tester.binding as AutomatedTestWidgetsFlutterBinding)
      .delayed(const Duration(milliseconds: 100));
  return tester.binding.hasScheduledFrame;
}

void main() {
  var budgetTaps = 0, balanceTaps = 0;

  Future<void> pump(
    WidgetTester tester, {
    double? spent = 30590,
    double limit = 60000,
    bool hidden = false,
    double balance = 316410.5,
    double scale = 1,
    Size size = const Size(360, 780),
  }) async {
    budgetTaps = balanceTaps = 0;
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: SingleChildScrollView(
            child: MoonHero(
              budget: spent == null
                  ? null
                  : MoonBudget(
                      spent: spent, limit: limit, now: DateTime(2026, 12, 27)),
              balance: balance,
              currencySymbol: 'Rs',
              hidden: hidden,
              onToggleHidden: () {},
              onBudgetTap: () => budgetTaps++,
              onBalanceTap: () => balanceTaps++,
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('reads out what is left, and opens the budget', (tester) async {
    await pump(tester);
    final left = find.bySemanticsLabel('Left to spend Rs 29,410, 49% left, '
        'Rs 5,882 a day for 5\u00A0days. Open budget');
    expect(left, findsOneWidget);
    await tester.tap(left);
    expect(budgetTaps, 1);
    await tester.tap(find.text('Total balance'));
    expect(balanceTaps, 1);
  });

  testWidgets('over budget says so with an icon, never a minus',
      (tester) async {
    await pump(tester, spent: 70000);
    expect(find.text('Over budget by'), findsOneWidget);
    expect(find.text('10,000'), findsOneWidget);
    expect(find.byType(Icon), findsNWidgets(3), reason: 'warning, ›, eye');
  });

  testWidgets('hidden shows no figure and no share of the budget',
      (tester) async {
    await pump(tester, hidden: true);
    expect(find.textContaining('29,410'), findsNothing);
    expect(find.textContaining('316,410'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('%|a day')), findsNothing);
  });

  testWidgets('without a budget the balance leads, with a way to set one',
      (tester) async {
    await pump(tester, spent: null);
    expect(find.text('Left to spend'), findsNothing);
    await tester.tap(find.text('Set a budget'));
    expect(budgetTaps, 1);
  });

  testWidgets('figures in the millions stay clear of the moon', (tester) async {
    await pump(tester, spent: 0, limit: 98765432);
    final moon = MoonSky.moonRect(360, 0);
    expect(tester.getRect(find.text('98,765,432')).right, lessThan(moon.left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('at 2x text the figures go below the moon', (tester) async {
    await pump(tester, scale: 2);
    final moon = MoonSky.moonRect(360, 0).translate(0, -MoonHero.headerHeight);
    expect(tester.getRect(find.text('Left to spend')).top,
        greaterThan(moon.bottom));
    expect(find.text('49% left'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the moon draws, wanes, and stops when it cannot be seen',
      (tester) async {
    await tester.runAsync(MoonSky.preload);
    Widget sky({double lit = 0.5, bool active = true, bool still = false}) =>
        MaterialApp(
          theme: AppTheme.dark,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: still),
              child: SingleChildScrollView(
                  child: MoonSky(lit: lit, active: active)),
            ),
          ),
        );
    await tester.pumpWidget(sky());
    await tester.pump(const Duration(seconds: 2));
    expect(
        find.descendant(
            of: find.byType(MoonSky), matching: find.byType(CustomPaint)),
        findsOneWidget);
    expect(await draws(tester), isTrue);

    await tester.pumpWidget(sky(active: false));
    await tester.pump(const Duration(seconds: 2));
    expect(await draws(tester), isFalse, reason: 'scrolled away');

    await tester.pumpWidget(sky(lit: 0.2));
    await tester.pump(const Duration(seconds: 2));
    expect(await draws(tester), isTrue);

    await tester.pumpWidget(sky(still: true));
    await tester.pump(const Duration(seconds: 2));
    expect(await draws(tester), isFalse, reason: 'reduced motion');
    expect(tester.takeException(), isNull);
  });

  testWidgets('rests on a hidden tab and under another page, then resumes',
      (tester) async {
    await tester.runAsync(MoonSky.preload);
    final nav = GlobalKey<NavigatorState>();
    Widget app(bool shown) => MaterialApp(
          navigatorKey: nav,
          theme: AppTheme.light,
          home: TickerMode(
            enabled: shown,
            child: const SingleChildScrollView(child: MoonSky(lit: 0.5)),
          ),
        );
    Future<bool> moving() async {
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 3));
      return draws(tester);
    }

    await tester.pumpWidget(app(true));
    expect(await moving(), isTrue);
    await tester.pumpWidget(app(false));
    expect(await moving(), isFalse, reason: 'hidden tab');
    await tester.pumpWidget(app(true));
    expect(await moving(), isTrue);

    // A see-through page, as the add sheet is.
    nav.currentState!.push(PageRouteBuilder<void>(
        opaque: false, pageBuilder: (_, __, ___) => const SizedBox()));
    expect(await moving(), isFalse, reason: 'under a sheet');
    nav.currentState!.pop();
    expect(await moving(), isTrue);
  });

  testWidgets('Where it went lists the parts and masks them when hidden',
      (tester) async {
    Future<void> show(bool hidden) => tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: WhereItWent(
              parts: const [
                ('Food', 500),
                ('Bills', 300),
                ('Shopping', 100),
                ('Health', 50),
                ('Transport', 25),
              ],
              currencySymbol: 'Rs',
              customCategories: const [],
              hidden: hidden,
              onSeeAll: () {},
            ),
          ),
        ));
    await show(false);
    expect(find.text('The rest'), findsOneWidget);
    expect(find.text('Rs 75'), findsOneWidget);
    await show(true);
    expect(find.text('Rs 75'), findsNothing);
    expect(find.text('Rs ••••'), findsNWidgets(4));
  });
}
