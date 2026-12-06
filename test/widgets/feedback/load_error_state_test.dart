import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/load_error_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, VoidCallback onRetry,
      {double scale = 1}) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: scale, maxScaleFactor: scale, child: child!),
      home: Scaffold(
        body: Center(
          child: SingleChildScrollView(
            child: LoadErrorState(
              title: "Couldn't load your transactions",
              message: 'Your records have not changed.',
              onRetry: onRetry,
            ),
          ),
        ),
      ),
    ));
  }

  testWidgets('shows the message and calls back on Retry', (tester) async {
    var taps = 0;
    await pump(tester, () => taps++);

    expect(find.text("Couldn't load your transactions"), findsOneWidget);
    await tester.tap(find.text('Retry'));

    expect(taps, 1);
  });

  testWidgets('lays out at 2x text without overflow', (tester) async {
    await pump(tester, () {}, scale: 2);

    expect(tester.takeException(), isNull);
    expect(find.text('Retry'), findsOneWidget);
  });
}
