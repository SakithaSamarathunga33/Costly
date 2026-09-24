import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/quick_add.dart';
import '../widgets/glass_bottom_nav.dart';
import 'analytics.dart';
import 'home_dashboard.dart';
import 'profile.dart';
import 'transactions_history.dart';

/// Lets a tab screen change tab without knowing about the shell.
class TabSwitcher extends InheritedWidget {
  const TabSwitcher({
    super.key,
    required this.select,
    required this.claimBack,
    required super.child,
  });

  final ValueChanged<int> select;

  /// Call from a tab's own `PopScope` handler when it used the back press
  /// (closing search, leaving selection mode) so the shell does not also act
  /// on it.
  final VoidCallback claimBack;

  /// Null when no shell is above [context] (tests, previews).
  static TabSwitcher? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TabSwitcher>();

  // [select] is the shell's method tear-off; it never changes meaning.
  @override
  bool updateShouldNotify(TabSwitcher oldWidget) => false;
}

/// The four bottom-nav tabs, kept alive in an [IndexedStack].
///
/// A tab is built the first time it is shown and kept afterwards, so
/// switching back is free and keeps scroll position, filters and search.
/// Hidden tabs have tickers off, so Home's orb and chart sweeps stop while
/// another tab is on screen.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    this.initialIndex = 0,
    @visibleForTesting this.tabs,
  });

  final int initialIndex;
  final List<Widget>? tabs;

  static const _defaultTabs = <Widget>[
    HomeDashboard(),
    TransactionsHistoryScreen(),
    AnalyticsScreen(),
    ProfileScreen(),
  ];

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index = widget.initialIndex;
  late final Set<int> _built = {widget.initialIndex};

  /// Set by [TabSwitcher.claimBack] while a back press is being dispatched.
  bool _backClaimed = false;

  @override
  void initState() {
    super.initState();
    QuickAdd.requested.addListener(_quickAdd);
    // A tap on the home widget's + may have arrived before the shell existed
    // (cold start, or while signed out).
    WidgetsBinding.instance.addPostFrameCallback((_) => _quickAdd());
  }

  @override
  void dispose() {
    QuickAdd.requested.removeListener(_quickAdd);
    super.dispose();
  }

  void _quickAdd() {
    if (!mounted || !QuickAdd.requested.value) return;
    QuickAdd.requested.value = false;
    Navigator.of(context).pushNamed('/add_expense');
  }

  void _select(int i) {
    if (i == _index) return;
    HapticFeedback.selectionClick();
    setState(() {
      _built.add(i);
      _index = i;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tabs = widget.tabs ?? MainShell._defaultTabs;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Flutter calls every PopScope on the route, the shell's included, in
        // no order a tab can rely on. Decide once they have all run: if a tab
        // used this press, it is spent.
        _backClaimed = false;
        scheduleMicrotask(() {
          if (!mounted || _backClaimed) return;
          if (_index != 0) {
            _select(0);
          } else if (!kIsWeb) {
            SystemNavigator.pop();
          }
        });
      },
      child: TabSwitcher(
        select: _select,
        claimBack: () => _backClaimed = true,
        // The bar sits outside every tab's Scaffold; this gives its text a
        // Material to render against.
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            fit: StackFit.expand,
            children: [
              IndexedStack(
                index: _index,
                sizing: StackFit.expand,
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    TickerMode(
                      enabled: i == _index,
                      child: _built.contains(i)
                          ? tabs[i]
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
              GlassBottomNav(currentIndex: _index, onSelect: _select),
            ],
          ),
        ),
      ),
    );
  }
}
