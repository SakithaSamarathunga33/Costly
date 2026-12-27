import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/layout/app_scaffold.dart';
import 'package:expense_tracker/widgets/layout/aurora_backdrop.dart';
import 'package:expense_tracker/widgets/layout/aurora_page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, {double scale = 1}) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                      padding: const EdgeInsets.only(top: 40),
                      textScaler: TextScaler.linear(scale)),
                  child: AppScaffold(
                    aurora: const AuroraPageHeader(
                      title: 'Budget',
                      figure: 'Rs 82,400',
                      figureCaption: 'left',
                    ),
                    body: ListView(children: [
                      for (var i = 0; i < 40; i++) Text('row $i')
                    ]),
                  ),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('an aurora page shows the hero, the figure and a back button',
      (tester) async {
    await pump(tester);
    expect(find.byType(AuroraHero), findsOneWidget);
    expect(find.text('Budget'), findsOneWidget);
    expect(find.text('Rs 82,400'), findsOneWidget);
    expect(find.text('left'), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
    // The title sits below the status bar inset.
    expect(tester.getTopLeft(find.text('Budget')).dy, greaterThan(40));
  });

  testWidgets('back pops the page', (tester) async {
    await pump(tester);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('fits at 2x text on a small phone', (tester) async {
    await pump(tester, scale: 2);
    expect(tester.takeException(), isNull);
    expect(find.text('row 0'), findsOneWidget, reason: 'body still shows');
  });

  testWidgets('the hero steps aside while the keyboard is up', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: MediaQuery(
        data: const MediaQueryData(
            size: Size(360, 780),
            padding: EdgeInsets.only(top: 40),
            viewInsets: EdgeInsets.only(bottom: 300)),
        child: AppScaffold(
          aurora: const AuroraPageHeader(title: 'Budget'),
          body: ListView(children: const [Text('row 0')]),
        ),
      ),
    ));
    expect(find.byType(AuroraHero), findsNothing);
    expect(find.text('row 0'), findsOneWidget);
    // Still clear of the status bar.
    expect(tester.getTopLeft(find.text('row 0')).dy, greaterThanOrEqualTo(40));
  });
}
