import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:provider/provider.dart';

import '../providers/profile_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../services/app_lock_service.dart';
import '../services/home_widget_service.dart';
import '../services/quick_add.dart';
import '../utils/widget_figures.dart';

/// Keeps the Android home-screen widget current and turns a tap on its +
/// into a [QuickAdd] request. Sits under the app's providers; does nothing
/// off Android.
class HomeWidgetUpdater extends StatefulWidget {
  const HomeWidgetUpdater({super.key, required this.child});

  final Widget child;

  @override
  State<HomeWidgetUpdater> createState() => _HomeWidgetUpdaterState();
}

class _HomeWidgetUpdaterState extends State<HomeWidgetUpdater> {
  static final bool _enabled = !kIsWeb && Platform.isAndroid;

  final _sync = HomeWidgetSync();
  late final TransactionProvider _tx = context.read<TransactionProvider>();
  late final ProfileProvider _auth = context.read<ProfileProvider>();
  late final WalletProvider _wallets = context.read<WalletProvider>();
  StreamSubscription<Uri?>? _clicks;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    if (!_enabled) return;
    for (final l in <Listenable>[_tx, _auth, _wallets, AppLock.enabled]) {
      l.addListener(_schedule);
    }
    _clicks = HomeWidget.widgetClicked.listen(_onLaunch);
    HomeWidget.initiallyLaunchedFromHomeWidget()
        .then(_onLaunch)
        .catchError((Object e) => debugPrint('Home widget launch: $e'));
    _schedule();
  }

  @override
  void dispose() {
    if (_enabled) {
      for (final l in <Listenable>[_tx, _auth, _wallets, AppLock.enabled]) {
        l.removeListener(_schedule);
      }
    }
    _clicks?.cancel();
    _debounce?.cancel();
    super.dispose();
  }

  void _onLaunch(Uri? uri) {
    if (uri?.host == 'add') QuickAdd.requested.value = true;
  }

  /// Providers notify in bursts (a fetch notifies several times), so figures
  /// go out a second after the last change. Hiding them goes out at once.
  void _schedule() {
    _debounce?.cancel();
    final push = decideWidgetPush(
      locked: AppLock.enabled.value,
      loggedIn: _auth.isSetUp,
      authBusy: !_auth.isInitialized || _auth.isLoading,
      txBusy: _tx.isLoading,
      txLoaded: _tx.hasLoaded,
      txFailed: _tx.loadFailed,
      figures: () => widgetFigures(
          _tx.allTransactions, DateTime.now(), _auth.currencySymbol,
          openingBalance: _wallets.totalOpeningBalance),
    );
    if (push == null) return;
    if (push.immediate) {
      _send(push);
    } else {
      _debounce = Timer(const Duration(seconds: 1), () => _send(push));
    }
  }

  Future<void> _send(WidgetPush push) async {
    try {
      await _sync.push(figures: push.figures, locked: push.locked);
    } catch (e) {
      debugPrint('Home widget: $e');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
