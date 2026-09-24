# Main shell: persistent tabs

Date: 2026-09-24
Status: approved in chat, awaiting spec review

## Goal

Switching between the four bottom-nav tabs (Home, Activity, Analytics,
Profile) should respond immediately and keep each tab's state. Today every
tap runs `pushReplacementNamed`, which destroys the current screen and builds
the next one from scratch, including its own nav bar.

Success means:

- A tab switch does not rebuild the destination screen once it has been
  visited; scroll position, filters and search text survive.
- The first frame after a tap is the nav bar's own animation, not the cost of
  building a screen.
- Android back from Activity, Analytics or Profile goes to Home; back on Home
  exits the app.

## Out of scope

Swipe-between-tabs, per-tab navigation stacks (pushed screens still go on the
root navigator), and any change to the nav bar's look.

## Design

### `MainShell` (`lib/screens/main_shell.dart`)

A `StatefulWidget` taking `initialIndex`. State:

- `_index` — the visible tab.
- `_built` — a `Set<int>` of tabs visited so far. A tab not in the set is a
  `SizedBox.shrink()` placeholder, so only visited tabs cost anything.

Body: `Stack` of an `IndexedStack(index: _index, children: [...])` and one
`GlassBottomNav(currentIndex: _index, onSelect: _select)`.

`_select(i)`: no-op when `i == _index`; otherwise `HapticFeedback.selectionClick()`,
add `i` to `_built`, `setState(() => _index = i)`.

Wrapped in a `PopScope(canPop: false)` whose handler:

1. `_index != 0` → `_select(0)`.
2. otherwise, off web → `SystemNavigator.pop()`.

Pushed routes (add sheet, budget settings…) sit above the shell on the root
navigator and pop normally, so the shell only sees back when it is on top.

### `TabSwitcher`

An `InheritedWidget` inside `main_shell.dart` exposing `select(int)` and a
static `TabSwitcher.maybeOf(context)`. Screens use it to change tab without
importing the shell's state. Home's "See all" calls
`TabSwitcher.maybeOf(context)?.select(1)` and falls back to
`pushNamed('/transactions_history')` when no shell is above it (tests,
previews).

### Routes (`lib/main.dart`)

`/home_dashboard`, `/transactions_history`, `/analytics`, `/profile` all return
`_fadeThroughRoute(MainShell(initialIndex: n))`. Login, register and splash
keep calling those names unchanged. The `/edit_transaction` fallback returns
`MainShell(initialIndex: 0)` instead of a bare `HomeDashboard`.

`/transactions_history` has no callers passing arguments today, but its
screen reads `ModalRoute.settings.arguments`. Inside the shell the route's
arguments are still the shell route's, so that keeps working if anything
passes them later.

### `GlassBottomNav`

- New required `ValueChanged<int> onSelect`; `_Tab` calls it instead of
  `pushReplacementNamed`. Haptics move to the shell.
- The bar now persists across switches, so the file-level `_lastIndex` and the
  `initState` replay are removed. `didUpdateWidget` already animates from the
  old index.
- `tabs` drops the `route` field.
- `visible` is removed: no screen passes it.

### The four screens

`HomeDashboard`, `TransactionsHistoryScreen`, `AnalyticsScreen`,
`ProfileScreen` each lose their `GlassBottomNav` and `RootBackHandler`.
`kGlassNavClearance` bottom padding stays, since the shell's bar still floats
over them.

Activity's selection-mode `PopScope` stays. Being deeper in the tree than the
shell's, it gets back first and exits selection mode without switching tab.

`RootBackHandler` remains for `SavingsGoalsScreen`, its only other user.

### Kept as is

`_bootFetchedUserId` in Home: logout/login still rebuild the shell, and the
flag stops a repeat fetch when the user returns through `/home_dashboard`.

## Testing

New `test/screens/main_shell_test.dart`, using fake tab children injected via
a `@visibleForTesting` `tabs` constructor parameter so the test needs no
providers or Firebase:

- A counter incremented in tab 1 is still there after switching to tab 2 and
  back (state kept).
- A tab never visited has not been built.
- Back on tab 2 switches to tab 0; back on tab 0 calls `SystemNavigator.pop`
  (asserted through the `SystemChannels.platform` mock).
- `TabSwitcher.maybeOf(context).select(1)` switches tab.

Updated:

- `test/widgets/glass_bottom_nav_test.dart` — pass `onSelect`; tapping a tab
  reports its index.
- `test/routes_test.dart` — the four tab routes build `MainShell` with the
  right `initialIndex`; the `/edit_transaction` fallback builds `MainShell`.
- `test/screens/screen_layout_test.dart` — screens no longer carry a nav bar;
  add the shell at index 0 to the layout sweep.

`flutter analyze` clean and the full suite green before commit.

## Docs

`CLAUDE.md` Navigation section: tabs live in `MainShell`, not separate routes;
`_lastIndex` paragraph removed; back behaviour described.
