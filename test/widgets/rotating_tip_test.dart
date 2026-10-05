import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/insights.dart';
import 'package:expense_tracker/widgets/rotating_tip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

Widget _host(
        {bool reduceMotion = false,
        List<Insight> insights = const [],
        ValueChanged<String>? onOpen}) =>
    MaterialApp(
      theme: AppTheme.dark,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(
            body: RotatingTip(insights: insights, onOpen: onOpen ?? (_) {})),
      ),
    );

Insight _insight(String title, {String route = '/analytics'}) => Insight(
      kind: InsightKind.monthTrend,
      tone: InsightTone.good,
      icon: Symbols.trending_down_rounded,
      title: title,
      message: '$title message',
      route: route,
      score: 10,
    );

String _shown(WidgetTester tester) => kTips
    .firstWhere((t) => find.text(t, skipOffstage: false).evaluate().isNotEmpty);

void main() {
  testWidgets('moves to a different tip every interval', (tester) async {
    await tester.pumpWidget(_host());
    final first = _shown(tester);
    await tester.pump(RotatingTip.interval);
    await tester.pumpAndSettle();
    expect(_shown(tester), isNot(first));
  });

  testWidgets('holds still under reduced motion', (tester) async {
    await tester.pumpWidget(_host(reduceMotion: true));
    final first = _shown(tester);
    await tester.pump(RotatingTip.interval * 3);
    await tester.pumpAndSettle();
    expect(_shown(tester), first);
  });

  testWidgets('shows an insight instead of a tip and opens its route',
      (tester) async {
    String? opened;
    await tester.pumpWidget(_host(
        insights: [_insight('Food is up 18%', route: '/budget_settings')],
        onOpen: (r) => opened = r));
    expect(find.text('Food is up 18%'), findsOneWidget);
    expect(find.text('Food is up 18% message'), findsOneWidget);
    expect(kTips.where((t) => find.text(t).evaluate().isNotEmpty), isEmpty);
    await tester.tap(find.byType(RotatingTip));
    expect(opened, '/budget_settings');
  });

  testWidgets('insights rotate in rank order and the index survives a shrink',
      (tester) async {
    final three = [_insight('A'), _insight('B'), _insight('C')];
    await tester.pumpWidget(_host(insights: three));
    expect(find.text('A'), findsOneWidget);
    await tester.pump(RotatingTip.interval);
    await tester.pumpAndSettle();
    await tester.pump(RotatingTip.interval);
    await tester.pumpAndSettle();
    expect(find.text('C'), findsOneWidget);
    await tester.pumpWidget(_host(insights: [_insight('Only')]));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Only'), findsOneWidget);
  });
}
