import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/rotating_tip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host({bool reduceMotion = false}) => MaterialApp(
      theme: AppTheme.dark,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(body: RotatingTip(onTap: () {})),
      ),
    );

String _shown(WidgetTester tester) => kTips.firstWhere(
    (t) => find.text(t, skipOffstage: false).evaluate().isNotEmpty);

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
}
