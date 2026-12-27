// test/widgets/money/balance_hero_card_test.dart
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/charts/sparkline.dart';
import 'package:expense_tracker/widgets/money/balance_hero_card.dart';

void main() {
  group('AuroraBalance', () {
    Future<void> pump(WidgetTester tester, {bool hidden = false}) async {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: AuroraBalance(
            balance: 286450,
            series: const [270000, 280000, 286450],
            period: BalancePeriod.month,
            onPeriodChanged: (_) {},
            income: 145000,
            expenses: 62380,
            changePercent: 4.2,
            currencySymbol: 'Rs',
            hidden: hidden,
            onToggleHidden: () {},
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    // After Revolut's graph drag (Open UI 1667894422): the figure follows
    // the finger and the label names the day; release restores both.
    testWidgets('scrubbing the chart shows the balance on that day',
        (tester) async {
      await pump(tester);
      final chart = tester.getRect(find.byType(Sparkline));
      final g =
          await tester.startGesture(chart.centerLeft + const Offset(2, 0));
      await g.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(find.textContaining(RegExp(r'^On ')), findsOneWidget);
      expect(find.text('Total balance'), findsNothing);
      expect(find.bySemanticsLabel(RegExp(r'^Balance on .*, Rs 270,000$')),
          findsOneWidget);

      await g.up();
      await tester.pumpAndSettle();
      expect(find.text('Total balance'), findsOneWidget);
      expect(
          find.bySemanticsLabel('Total balance, Rs 286,450'), findsOneWidget);
    });

    testWidgets('hiding mid-drag drops the point; showing again is today',
        (tester) async {
      await pump(tester);
      final chart = tester.getRect(find.byType(Sparkline));
      final g =
          await tester.startGesture(chart.centerLeft + const Offset(2, 0));
      await g.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(find.textContaining(RegExp(r'^On ')), findsOneWidget);

      await pump(tester, hidden: true); // no release ever reaches the chart
      await pump(tester);
      expect(find.text('Total balance'), findsOneWidget);
      expect(
          find.bySemanticsLabel('Total balance, Rs 286,450'), findsOneWidget);
      await g.up();
    });

    testWidgets('a hidden balance is never revealed by scrubbing',
        (tester) async {
      await pump(tester, hidden: true);
      final chart = tester.getRect(find.byType(Sparkline));
      final g =
          await tester.startGesture(chart.centerLeft + const Offset(2, 0));
      await g.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(find.textContaining(RegExp(r'^On ')), findsNothing);
      expect(find.textContaining('270,000'), findsNothing);
      await g.up();
    });

    testWidgets('signs the income and expense chips and shows the change',
        (tester) async {
      await pump(tester);
      expect(find.text('+Rs 145,000'), findsOneWidget);
      expect(find.text('−Rs 62,380'), findsOneWidget);
      expect(find.textContaining('+4.2%'), findsOneWidget);
      expect(
          find.bySemanticsLabel('Total balance, Rs 286,450'), findsOneWidget);
    });

    testWidgets('hiding the balance masks the chips and the change too',
        (tester) async {
      await pump(tester, hidden: true);
      expect(find.textContaining('145,000'), findsNothing);
      expect(find.textContaining('62,380'), findsNothing);
      expect(find.textContaining('4.2%'), findsNothing);
      expect(find.bySemanticsLabel('Total balance, hidden'), findsOneWidget);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('a 7-digit balance fits a 360px phone at ${scale}x text',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
                size: const Size(360, 780),
                textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: AuroraBalance(
                  balance: 12345678.9,
                  series: const [1, 2, 3],
                  period: BalancePeriod.quarter,
                  onPeriodChanged: (_) {},
                  income: 1450000,
                  expenses: 6238000,
                  changePercent: -11.4,
                  currencySymbol: 'Rs',
                  onToggleHidden: () {},
                ),
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('+Rs 1,450,000'), findsOneWidget);
        expect(find.text('−Rs 6,238,000'), findsOneWidget);
      });
    }

    testWidgets('"Total balance" is read once, not as heading and label',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester);
      expect(find.bySemanticsLabel(RegExp('Total balance')), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the period pill is at least 44dp tall to tap', (tester) async {
      await pump(tester);
      final size = tester.getSize(find.byType(PopupMenuButton<BalancePeriod>));
      expect(size.height, greaterThanOrEqualTo(44));
    });

    testWidgets('the period label is whole at 2x text on a 360dp phone',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 2, maxScaleFactor: 2, child: child!),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AuroraBalance(
              balance: 12345678.9,
              series: const [1, 2, 3],
              period: BalancePeriod.month,
              onPeriodChanged: (_) {},
              income: 1450000,
              expenses: 6238000,
              currencySymbol: 'Rs',
              onToggleHidden: () {},
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final p = tester.renderObject<RenderParagraph>(find.text('This Month'));
      expect(p.didExceedMaxLines, isFalse);
      expect(tester.takeException(), isNull);
    });
  });
}
