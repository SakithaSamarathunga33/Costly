import 'package:expense_tracker/services/home_widget_service.dart';
import 'package:expense_tracker/utils/widget_figures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Map<String, String?> saved;
  late int refreshes;
  late HomeWidgetSync sync;

  setUp(() {
    saved = {};
    refreshes = 0;
    sync = HomeWidgetSync(
      save: (k, v) async => saved[k] = v,
      refresh: () async => refreshes++,
    );
  });

  const figures = WidgetFigures('September', 'Rs 42,300', 'Rs 118,000');

  test('signed in and unlocked: the figures go to the widget', () async {
    await sync.push(figures: figures, locked: false);
    expect(saved, {
      'state': 'ok',
      'month': 'September',
      'spent': 'Rs 42,300',
      'balance': 'Rs 118,000',
    });
    expect(refreshes, 1);
  });

  test('app lock on: no figures reach the home screen', () async {
    await sync.push(figures: figures, locked: false);
    await sync.push(figures: figures, locked: true);
    expect(saved['state'], 'locked');
    expect(saved['spent'], isNull);
    expect(saved['balance'], isNull);
    expect(saved['month'], isNull);
  });

  test('signed out: the last user\'s figures are cleared', () async {
    await sync.push(figures: figures, locked: false);
    await sync.push(figures: null, locked: false);
    expect(saved['state'], 'signed_out');
    expect(saved['spent'], isNull);
    expect(saved['balance'], isNull);
  });

  test('an unchanged push is skipped, a changed one goes out', () async {
    await sync.push(figures: figures, locked: false);
    await sync.push(figures: figures, locked: false);
    await sync.push(
        figures: const WidgetFigures('September', 'Rs 42,300', 'Rs 118,000'),
        locked: false);
    expect(refreshes, 1, reason: 'five platform calls only on a change');

    await sync.push(
        figures: const WidgetFigures('September', 'Rs 43,000', 'Rs 118,000'),
        locked: false);
    expect(refreshes, 2);
    expect(saved['spent'], 'Rs 43,000');

    // Lock, then the same figures again: the widget must show them again.
    await sync.push(figures: figures, locked: true);
    await sync.push(figures: figures, locked: true);
    expect(refreshes, 3);
    await sync.push(
        figures: const WidgetFigures('September', 'Rs 43,000', 'Rs 118,000'),
        locked: false);
    expect(refreshes, 4);
    expect(saved['state'], 'ok');
  });

  test('a failed push is retried, not remembered as sent', () async {
    var fail = true;
    final flaky = HomeWidgetSync(
      save: (k, v) async => saved[k] = v,
      refresh: () async {
        refreshes++;
        if (fail) throw Exception('widget gone');
      },
    );
    await expectLater(
        flaky.push(figures: figures, locked: false), throwsException);
    fail = false;
    await flaky.push(figures: figures, locked: false);
    expect(refreshes, 2);
  });

  group('decideWidgetPush', () {
    WidgetPush? decide({
      bool locked = false,
      bool loggedIn = true,
      bool authBusy = false,
      bool txBusy = false,
      bool txLoaded = true,
      bool txFailed = false,
    }) =>
        decideWidgetPush(
          locked: locked,
          loggedIn: loggedIn,
          authBusy: authBusy,
          txBusy: txBusy,
          txLoaded: txLoaded,
          txFailed: txFailed,
          figures: () => figures,
        );

    test('a failed fetch (say after an erase) hides the old figures at once',
        () {
      final p = decide(txLoaded: false, txFailed: true);
      expect(p, isNotNull);
      expect(p!.figures, isNull);
      expect(p.immediate, isTrue);
    });

    test('app lock hides the figures at once, even mid-startup', () {
      final p = decide(locked: true, authBusy: true, txBusy: true);
      expect(p!.locked, isTrue);
      expect(p.figures, isNull);
      expect(p.immediate, isTrue);
    });

    test('signing out clears the widget at once', () {
      final p = decide(loggedIn: false);
      expect(p!.figures, isNull);
      expect(p.immediate, isTrue);
    });

    test('waits while auth is still starting, instead of saying signed out',
        () {
      expect(decide(loggedIn: false, authBusy: true), isNull);
    });

    test('waits while transactions load, instead of showing zeros', () {
      expect(decide(txBusy: true), isNull);
      expect(decide(txLoaded: false), isNull);
    });

    test('loaded figures go out after the debounce', () {
      final p = decide();
      expect(p!.figures, figures);
      expect(p.immediate, isFalse);
    });
  });
}
