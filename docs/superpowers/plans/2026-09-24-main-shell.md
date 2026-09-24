# Main Shell Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the four bottom-nav tabs persistent, so switching tabs never rebuilds a visited screen and responds on the first frame.

**Architecture:** A new `MainShell` route holds Home, Activity, Analytics and Profile in an `IndexedStack`, building each tab lazily on first visit, with one shared `GlassBottomNav`. The nav bar reports taps through an `onSelect` callback instead of pushing routes. A `TabSwitcher` InheritedWidget lets screens change tab, and a `PopScope` in the shell sends back to Home before exiting.

**Tech Stack:** Flutter 3.47 (Dart 3), `provider`, `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-09-24-main-shell-design.md`

## Global Constraints

- Tab order is fixed: 0 Home, 1 Activity, 2 Analytics, 3 Profile.
- Routes `/home_dashboard`, `/transactions_history`, `/analytics`, `/profile` keep their names; callers (login, register, splash) are not changed.
- Scrollable tab screens keep `kGlassNavClearance` bottom padding.
- Icons stay `Symbols.*_rounded`; no visual change to the nav bar.
- Run Flutter as `C:\flutter\bin\flutter.bat` (not on PATH in this environment).
- `flutter analyze` must report nothing beyond the existing `avoid_print` infos in `create_sample_user.dart`; full `flutter test` green before each commit.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>`. Do not push.

## Review Focus

- Offstage tabs must not keep animating: Home's drifting orb and chart sweeps would burn frames while hidden. Each offstage tab is wrapped in `TickerMode(enabled: false)` — test in Task 2.
- Back while Activity is in selection mode must exit selection mode, not switch tab. Activity's own `PopScope` sits deeper than the shell's and wins — test in Task 3.
- Back on a non-Home tab goes to Home; back on Home exits — test in Task 2.
- Tapping the tab that is already active does nothing (no haptic, no rebuild) — test in Task 1.
- Nav bar text sits outside any Scaffold, so it needs a `Material` ancestor or it renders with the yellow debug underline — shell wraps its Stack in `Material(type: MaterialType.transparency)`; asserted in Task 2 via `find.byType(Material)` ancestor of the bar.

---

### Task 1: Nav bar reports taps through `onSelect`

**Files:**
- Modify: `lib/widgets/glass_bottom_nav.dart`
- Test: `test/widgets/glass_bottom_nav_test.dart`

**Interfaces:**
- Produces: `GlassBottomNav({required int currentIndex, ValueChanged<int>? onSelect, bool visible = true})`. When `onSelect` is non-null, tapping an inactive tab calls `onSelect(index)` and nothing else. When null, the old `pushReplacementNamed` behaviour remains (removed in Task 3).

- [ ] **Step 1: Write the failing test**

Append inside `main()` in `test/widgets/glass_bottom_nav_test.dart`:

```dart
  testWidgets('tapping an inactive tab reports its index, the active one does not',
      (tester) async {
    final picked = <int>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Stack(children: [
          GlassBottomNav(currentIndex: 0, onSelect: picked.add),
        ]),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.bySemanticsLabel('Analytics'));
    await tester.tap(find.bySemanticsLabel('Home'));

    expect(picked, [2]);
  });
```

- [ ] **Step 2: Run test to verify it fails**

Run: `C:\flutter\bin\flutter.bat test test/widgets/glass_bottom_nav_test.dart`
Expected: compile error "No named parameter with the name 'onSelect'".

- [ ] **Step 3: Implement**

In `lib/widgets/glass_bottom_nav.dart`:

Constructor and field:

```dart
  const GlassBottomNav({
    super.key,
    required this.currentIndex,
    this.onSelect,
    this.visible = true,
  });

  final int currentIndex;

  /// Called with the tapped tab's index. The shell owns the switch.
  final ValueChanged<int>? onSelect;
  final bool visible;
```

Pass it to each `_Tab` in `build` (add the argument next to `colors: colors,`):

```dart
                                      onSelect: widget.onSelect,
```

In `_Tab`, add the field and constructor parameter:

```dart
  const _Tab({
    required this.index,
    required this.active,
    required this.progress,
    required this.justArrived,
    required this.colors,
    required this.onSelect,
  });
  ...
  final ValueChanged<int>? onSelect;
```

Replace the `onTap:` expression:

```dart
        onTap: active
            ? null
            : () {
                if (onSelect != null) return onSelect!(index);
                HapticFeedback.selectionClick();
                Navigator.pushReplacementNamed(context, tab.route);
              },
```

- [ ] **Step 4: Run tests**

Run: `C:\flutter\bin\flutter.bat test test/widgets/glass_bottom_nav_test.dart`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add lib/widgets/glass_bottom_nav.dart test/widgets/glass_bottom_nav_test.dart
git commit -m "feat: GlassBottomNav reports taps through onSelect"
```

---

### Task 2: `MainShell` and `TabSwitcher`

**Files:**
- Create: `lib/screens/main_shell.dart`
- Test: `test/screens/main_shell_test.dart`

**Interfaces:**
- Consumes: `GlassBottomNav(currentIndex:, onSelect:)` from Task 1.
- Produces:
  - `MainShell({Key? key, int initialIndex = 0, @visibleForTesting List<Widget>? tabs})`
  - `TabSwitcher.maybeOf(BuildContext) → TabSwitcher?`, with `ValueChanged<int> select`.

- [ ] **Step 1: Write the failing tests**

Create `test/screens/main_shell_test.dart`:

```dart
import 'package:expense_tracker/screens/main_shell.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/glass_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stand-in tab: a counter, so a test can tell a kept tab from a rebuilt one.
class _Counter extends StatefulWidget {
  const _Counter(this.name, {super.key});
  final String name;
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var _n = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${widget.name} $_n'),
            TextButton(
              onPressed: () => setState(() => _n++),
              child: Text('bump ${widget.name}'),
            ),
            TextButton(
              onPressed: () => TabSwitcher.maybeOf(context)?.select(1),
              child: Text('jump from ${widget.name}'),
            ),
          ]),
        ),
      );
}

Widget _app({int initialIndex = 0}) => MaterialApp(
      theme: AppTheme.dark,
      home: MainShell(
        initialIndex: initialIndex,
        tabs: const [
          _Counter('home', key: ValueKey('t0')),
          _Counter('activity', key: ValueKey('t1')),
          _Counter('analytics', key: ValueKey('t2')),
          _Counter('profile', key: ValueKey('t3')),
        ],
      ),
    );

Future<void> _settle(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 1));

void main() {
  testWidgets('a visited tab keeps its state across switches', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(find.text('bump home'));
    await tester.pump();
    expect(find.text('home 1'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Analytics'));
    await _settle(tester);
    await tester.tap(find.bySemanticsLabel('Home'));
    await _settle(tester);

    expect(find.text('home 1'), findsOneWidget);
  });

  testWidgets('a tab is not built until it is first visited', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    expect(find.byKey(const ValueKey('t2'), skipOffstage: false), findsNothing);

    await tester.tap(find.bySemanticsLabel('Analytics'));
    await _settle(tester);
    expect(find.byKey(const ValueKey('t2')), findsOneWidget);
  });

  testWidgets('hidden tabs have their tickers turned off', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);
    await tester.tap(find.bySemanticsLabel('Profile'));
    await _settle(tester);

    final home = tester.element(find.byKey(const ValueKey('t0'), skipOffstage: false));
    final profile = tester.element(find.byKey(const ValueKey('t3')));
    expect(TickerMode.valuesOf(home).enabled, isFalse);
    expect(TickerMode.valuesOf(profile).enabled, isTrue);
  });

  testWidgets('the nav bar sits inside a Material', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);
    expect(
      find.ancestor(
          of: find.byType(GlassBottomNav), matching: find.byType(Material)),
      findsWidgets,
    );
  });

  testWidgets('TabSwitcher lets a screen change tab', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(find.text('jump from home'));
    await _settle(tester);
    expect(find.text('activity 0'), findsOneWidget);
  });

  testWidgets('back on another tab goes Home, back on Home exits',
      (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(_app(initialIndex: 2));
    await _settle(tester);

    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text('home 0'), findsOneWidget);
    expect(calls, isNot(contains('SystemNavigator.pop')));

    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(calls, contains('SystemNavigator.pop'));
  });
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `C:\flutter\bin\flutter.bat test test/screens/main_shell_test.dart`
Expected: compile error "Target of URI doesn't exist: 'package:expense_tracker/screens/main_shell.dart'".

- [ ] **Step 3: Implement**

Create `lib/screens/main_shell.dart`:

```dart
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/glass_bottom_nav.dart';
import 'analytics.dart';
import 'home_dashboard.dart';
import 'profile.dart';
import 'transactions_history.dart';

/// Lets a tab screen change tab without knowing about the shell.
class TabSwitcher extends InheritedWidget {
  const TabSwitcher({super.key, required this.select, required super.child});

  final ValueChanged<int> select;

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
        if (_index != 0) {
          _select(0);
        } else if (!kIsWeb) {
          SystemNavigator.pop();
        }
      },
      child: TabSwitcher(
        select: _select,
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
```

- [ ] **Step 4: Run tests**

Run: `C:\flutter\bin\flutter.bat test test/screens/main_shell_test.dart`
Expected: all 6 pass.

- [ ] **Step 5: Commit**

```bash
git add lib/screens/main_shell.dart test/screens/main_shell_test.dart
git commit -m "feat: MainShell keeps the four tabs alive"
```

---

### Task 3: Route the tabs through the shell and strip per-screen nav

**Files:**
- Modify: `lib/main.dart` (the four tab cases and the `/edit_transaction` fallback in `generateRoute`)
- Modify: `lib/widgets/glass_bottom_nav.dart`
- Modify: `lib/screens/home_dashboard.dart`, `lib/screens/transactions_history.dart`, `lib/screens/analytics.dart`, `lib/screens/profile.dart`
- Test: `test/routes_test.dart`, `test/widgets/glass_bottom_nav_test.dart`, `test/screens/screen_layout_test.dart`

**Interfaces:**
- Consumes: `MainShell(initialIndex:)`, `TabSwitcher.maybeOf` from Task 2.
- Produces: `GlassBottomNav({required int currentIndex, required ValueChanged<int> onSelect})`; `GlassBottomNav.tabs` records are `({String label, IconData icon})`.

- [ ] **Step 1: Write the failing tests**

In `test/routes_test.dart` add the import `import 'package:expense_tracker/screens/main_shell.dart';`, change the `/edit_transaction` fallback expectation to `isA<MainShell>()`, and append:

```dart
  testWidgets('the four tab routes open the shell on their tab', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    const tabs = {
      '/home_dashboard': 0,
      '/transactions_history': 1,
      '/analytics': 2,
      '/profile': 3,
    };
    for (final MapEntry(key: name, value: index) in tabs.entries) {
      final page = _pageOf(ctx, RouteSettings(name: name));
      expect(page, isA<MainShell>(), reason: name);
      expect((page as MainShell).initialIndex, index, reason: name);
    }
  });
```

Remove the now-unused `home_dashboard.dart` import from `routes_test.dart` if analyze flags it.

In `test/screens/screen_layout_test.dart`, add the import for `main_shell.dart` and add to the `screens` map:

```dart
    'shell': () => const MainShell(),
```

Append this test to `screen_layout_test.dart` (it uses the file's existing `_providers()` and `settle`):

```dart
  testWidgets('back in Activity selection mode exits selection, not the tab',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: _providers(),
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const MainShell(initialIndex: 1),
      ),
    ));
    await settle(tester);

    // Enter selection mode through the header's checklist action.
    await tester.tap(find.bySemanticsLabel('Select transactions'));
    await settle(tester);
    expect(find.text('Select all'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);

    expect(find.text('Select all'), findsNothing);
    expect(find.byType(TransactionsHistoryScreen), findsOneWidget);
  });
```

`'Select transactions'` is the `CircleIconButton` label at `transactions_history.dart:454`; `'Select all'` is the `Text` in `AppTopBar.selection` (`app_top_bar.dart:135`).

In `test/widgets/glass_bottom_nav_test.dart`, pass `onSelect: (_) {}` to the two existing `GlassBottomNav(currentIndex: …)` constructions (drop the `const` on those `Scaffold`s).

- [ ] **Step 2: Run tests to verify they fail**

Run: `C:\flutter\bin\flutter.bat test test/routes_test.dart`
Expected: FAIL — `/home_dashboard` builds `HomeDashboard`, not `MainShell`.

- [ ] **Step 3: Route the tabs**

In `lib/main.dart` add `import 'screens/main_shell.dart';` and change the cases:

```dart
    case '/home_dashboard':
      return _fadeThroughRoute(const MainShell());
```
```dart
      return _slideUpRoute(const MainShell());
```
(that second one is the `/edit_transaction` fallback that returned `HomeDashboard`)
```dart
    case '/transactions_history':
      return _fadeThroughRoute(const MainShell(initialIndex: 1));
    case '/analytics':
      return _fadeThroughRoute(const MainShell(initialIndex: 2));
    case '/profile':
      return _fadeThroughRoute(const MainShell(initialIndex: 3));
```

Remove imports in `main.dart` that become unused (`analytics.dart`, `profile.dart`, `transactions_history.dart`, `home_dashboard.dart`) only if `flutter analyze` reports them.

- [ ] **Step 4: Strip per-screen nav and back handling**

`lib/screens/home_dashboard.dart`:
- Replace `return RootBackHandler(\n      child: Scaffold(` with `return Scaffold(` and delete the matching extra `),` before the final `);` of `build`.
- Delete the line `            const GlassBottomNav(currentIndex: 0),`.
- Delete `import '../widgets/root_back_handler.dart';`. Keep the `glass_bottom_nav.dart` import (`kGlassNavClearance`).
- Add `import 'main_shell.dart';` and change the "See all" handler:

```dart
                                    onTrailingTap: () {
                                      final tabs = TabSwitcher.maybeOf(context);
                                      if (tabs != null) return tabs.select(1);
                                      Navigator.pushNamed(
                                          context, '/transactions_history');
                                    },
```

`lib/screens/analytics.dart` and `lib/screens/profile.dart`: same unwrap of `RootBackHandler`, delete `const GlassBottomNav(currentIndex: 2),` / `const GlassBottomNav(currentIndex: 3),`, delete the `root_back_handler.dart` import.

`lib/screens/transactions_history.dart`: its outer `PopScope` stays. Replace `child: RootBackHandler(\n        child: Scaffold(` with `child: Scaffold(`, delete the matching extra `),`, delete `const GlassBottomNav(currentIndex: 1),` and the `root_back_handler.dart` import.

The end of each `build` goes from

```dart
          ],
        ),
      ),
    );
  }
```
to
```dart
          ],
        ),
    );
  }
```
then run `dart format` on the file.

- [ ] **Step 5: Make `onSelect` required and drop the old routing**

In `lib/widgets/glass_bottom_nav.dart`:
- Delete the `_lastIndex` top-level variable and its doc comment and `ponytail:` comment.
- `tabs`: drop every `route:` field, e.g. `(label: 'Home', icon: Symbols.home_rounded),`.
- Constructor: `const GlassBottomNav({super.key, required this.currentIndex, required this.onSelect});`, field `final ValueChanged<int> onSelect;`, delete `visible` and the `AnimatedSlide` wrapper (its child `LayoutBuilder` becomes the `Positioned`'s child).
- `initState` becomes:

```dart
  @override
  void initState() {
    super.initState();
    _from = widget.currentIndex;
    _ctrl.value = 1;
  }
```

- `didUpdateWidget` loses the `_lastIndex = widget.currentIndex;` line.
- `_Tab.onSelect` becomes `final ValueChanged<int> onSelect;` and `onTap:` becomes `onTap: active ? null : () => onSelect(index),`. Delete the `services.dart` import if unused.
- Update the file's top doc comment on the class: switching tabs animates via `didUpdateWidget` because the bar persists inside `MainShell`.

- [ ] **Step 6: Run analyze and the full suite**

Run: `C:\flutter\bin\flutter.bat analyze` then `C:\flutter\bin\flutter.bat test`
Expected: analyze shows only the known `avoid_print` infos; all tests pass.

- [ ] **Step 7: Commit**

```bash
git add lib test
git commit -m "feat: tabs live in MainShell; back goes Home before exiting"
```

---

### Task 4: Docs

**Files:**
- Modify: `CLAUDE.md` (Navigation section)

- [ ] **Step 1: Update CLAUDE.md**

In the Navigation section:
- Replace the first paragraph's tab description with: "`MainShell` (`lib/screens/main_shell.dart`) holds the four tabs — **Home · Activity · Analytics · Profile** — in an `IndexedStack`, building each on first visit and keeping it. Hidden tabs run with `TickerMode` off. One `GlassBottomNav` floats over them and reports taps through `onSelect`. The four tab route names all open the shell on their tab. Back on a non-Home tab goes Home; back on Home exits. Screens switch tab with `TabSwitcher.maybeOf(context)?.select(i)`."
- In the transition paragraph, delete the sentence starting "Because tabs navigate with `pushReplacementNamed`" through "animate *from* there."
- `_fadeThroughRoute` bullet: "entering the shell (login, splash): 160ms fade plus an 8px horizontal shift."

- [ ] **Step 2: Commit**

```bash
git add CLAUDE.md
git commit -m "docs: navigation runs through MainShell"
```
