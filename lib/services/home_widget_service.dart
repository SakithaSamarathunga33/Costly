import 'package:home_widget/home_widget.dart';

import '../utils/widget_figures.dart';

/// Writes what the Android home-screen widget shows and asks it to redraw.
///
/// The widget reads `state` first: `ok` shows the figures, `locked` and
/// `signed_out` show a line of text instead. Figures are written as null in
/// those states so a locked or signed-out phone never keeps a balance on its
/// home screen.
class HomeWidgetSync {
  HomeWidgetSync({
    Future<void> Function(String key, String? value)? save,
    Future<void> Function()? refresh,
  })  : _save = save ?? ((k, v) => HomeWidget.saveWidgetData<String>(k, v)),
        _refresh =
            refresh ?? (() => HomeWidget.updateWidget(androidName: _provider));

  /// Kotlin class in android/app/src/main/kotlin/.../CostlyWidgetProvider.kt.
  static const _provider = 'CostlyWidgetProvider';

  final Future<void> Function(String key, String? value) _save;
  final Future<void> Function() _refresh;

  Future<void> push({WidgetFigures? figures, required bool locked}) async {
    final show = figures != null && !locked;
    await _save(
        'state', locked ? 'locked' : (figures == null ? 'signed_out' : 'ok'));
    await _save('month', show ? figures.month : null);
    await _save('spent', show ? figures.spent : null);
    await _save('balance', show ? figures.balance : null);
    await _refresh();
  }
}

/// One push to the widget: figures (null unless showing them), whether the
/// app is locked, and whether it must go out now rather than after the
/// debounce.
class WidgetPush {
  const WidgetPush(this.figures, this.locked, this.immediate);
  final WidgetFigures? figures;
  final bool locked;
  final bool immediate;
}

/// What to tell the widget right now, or null to wait.
///
/// Hiding figures (lock on, signed out) goes out immediately, so a swipe-away
/// straight after cannot leave a balance on the home screen. Showing figures
/// waits for auth and the transaction fetch to settle; pushing during a slow
/// cold start would flash "sign in" or "Rs 0" over the right numbers.
WidgetPush? decideWidgetPush({
  required bool locked,
  required bool loggedIn,
  required bool authBusy,
  required bool txBusy,
  required bool txLoaded,
  required WidgetFigures Function() figures,
}) {
  if (locked) return const WidgetPush(null, true, true);
  if (authBusy) return null;
  if (!loggedIn) return const WidgetPush(null, false, true);
  if (txBusy || !txLoaded) return null;
  return WidgetPush(figures(), false, false);
}
