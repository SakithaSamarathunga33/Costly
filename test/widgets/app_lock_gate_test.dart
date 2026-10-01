import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/app_lock_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('shouldLock', () {
    final t0 = DateTime(2026, 9, 24, 10);

    test('locks after a minute or more away', () {
      expect(shouldLock(pausedAt: t0, now: t0.add(const Duration(minutes: 1))),
          isTrue);
    });

    test('does not lock after a short trip away', () {
      expect(
          shouldLock(pausedAt: t0, now: t0.add(const Duration(seconds: 59))),
          isFalse);
    });

    test('"Immediately" locks after any trip away', () {
      expect(
          shouldLock(
              pausedAt: t0,
              now: t0.add(const Duration(seconds: 1)),
              grace: Duration.zero),
          isTrue);
    });

    test('does not lock when the app was never backgrounded', () {
      expect(shouldLock(pausedAt: null, now: t0), isFalse);
    });
  });

  group('AppLockGate', () {
    late DateTime clock;
    late List<bool> answers;
    late int prompts;

    Widget app({required bool enabled}) => MaterialApp(
          theme: AppTheme.dark,
          home: const Text('secret balance'),
          builder: (context, child) => AppLockGate(
            enabled: enabled,
            now: () => clock,
            authenticate: () async {
              prompts++;
              return answers.removeAt(0);
            },
            child: child!,
          ),
        );

    setUp(() {
      clock = DateTime(2026, 9, 24, 10);
      answers = [];
      prompts = 0;
    });

    testWidgets('disabled: the app shows straight away', (tester) async {
      await tester.pumpWidget(app(enabled: false));
      await tester.pumpAndSettle();
      expect(find.text('secret balance'), findsOneWidget);
      expect(find.text('Costly is locked'), findsNothing);
      expect(prompts, 0);
    });

    testWidgets('enabled: locked on launch until the check passes',
        (tester) async {
      answers = [false, true];
      await tester.pumpWidget(app(enabled: true));
      await tester.pumpAndSettle();

      // The prompt opens by itself on launch; a cancelled check stays locked.
      expect(prompts, 1);
      expect(find.text('Costly is locked'), findsOneWidget);
      expect(find.text('secret balance'), findsNothing);

      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();
      expect(prompts, 2);
      expect(find.text('Costly is locked'), findsNothing);
      expect(find.text('secret balance'), findsOneWidget);
    });

    testWidgets('locks again after a minute in the background',
        (tester) async {
      answers = [true, true];
      await tester.pumpWidget(app(enabled: true));
      await tester.pumpAndSettle();
      expect(find.text('secret balance'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      clock = clock.add(const Duration(seconds: 90));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(prompts, 2);
      expect(find.text('secret balance'), findsOneWidget);
    });

    testWidgets('a quick trip away does not ask again', (tester) async {
      answers = [true];
      await tester.pumpWidget(app(enabled: true));
      await tester.pumpAndSettle();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      clock = clock.add(const Duration(seconds: 20));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(prompts, 1);
      expect(find.text('secret balance'), findsOneWidget);
    });
  });
}
