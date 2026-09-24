import 'package:flutter/foundation.dart';

/// A pending "open Add expense" request from the home widget's + button.
///
/// Set by `HomeWidgetUpdater`; `MainShell` consumes it on first build or live
/// while mounted, so it survives a cold start and a signed-out launch.
class QuickAdd {
  QuickAdd._();

  static final requested = ValueNotifier<bool>(false);
}
