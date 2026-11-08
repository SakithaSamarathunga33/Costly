import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/attempt_write.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late BuildContext context;

  Future<void> pump(WidgetTester tester, {bool show = true}) =>
      tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: show
            ? Builder(builder: (c) {
                context = c;
                return const Scaffold();
              })
            : const SizedBox(),
      ));

  /// Error toasts stay up for 8s; let the timer finish before the test ends.
  Future<void> drainToast(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
  }

  testWidgets('a write that works reports success and shows nothing',
      (tester) async {
    await pump(tester);
    var ran = false;

    final ok = await attemptWrite(context, () async => ran = true,
        failure: "Couldn't delete it");
    await tester.pump();

    expect(ok, isTrue);
    expect(ran, isTrue);
    expect(find.text("Couldn't delete it"), findsNothing);
  });

  testWidgets('a failed write says what failed', (tester) async {
    await pump(tester);

    final ok = await attemptWrite(
        context, () async => throw Exception('disk full'),
        failure: "Couldn't delete it");
    await tester.pump();

    expect(ok, isFalse);
    expect(find.text("Couldn't delete it"), findsOneWidget);
    await drainToast(tester);
  });

  testWidgets('a failure after the screen has gone does not crash',
      (tester) async {
    await pump(tester);
    final gone = context;
    await pump(tester, show: false);

    final ok = await attemptWrite(gone, () async => throw Exception('disk'),
        failure: "Couldn't delete it");

    expect(ok, isFalse);
    expect(tester.takeException(), isNull);
  });
}
