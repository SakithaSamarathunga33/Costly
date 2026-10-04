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

  group('decideWidgetPush', () {
    WidgetPush? decide({
      bool locked = false,
      bool loggedIn = true,
      bool authBusy = false,
      bool txBusy = false,
      bool txLoaded = true,
    }) =>
        decideWidgetPush(
          locked: locked,
          loggedIn: loggedIn,
          authBusy: authBusy,
          txBusy: txBusy,
          txLoaded: txLoaded,
          figures: () => figures,
        );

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
