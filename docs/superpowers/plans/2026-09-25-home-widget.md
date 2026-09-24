# Home Widget Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** An Android home-screen widget showing this month's spend and the balance, with a + that opens Add expense.

**Architecture:**
- The pure `widgetFigures()` computes the numbers.
- `HomeWidgetSync` writes them through `home_widget`, hiding them when locked or signed out.
- `HomeWidgetUpdater` (under the providers) debounces provider changes into pushes and turns widget launches into a `QuickAdd` request, which `MainShell` consumes.
- The native `CostlyWidgetProvider` renders a RemoteViews layout.

**Tech Stack:** Flutter 3.47, `home_widget` 0.10, Kotlin, Android RemoteViews.

**Spec:** `docs/superpowers/specs/2026-09-25-home-widget-design.md`

## Global Constraints

- The widget shows no figures while `AppLock.enabled` is true or no user is signed in.
- The provider class is `com.example.expense_tracker.CostlyWidgetProvider`. The Dart side calls `HomeWidget.updateWidget(androidName: 'CostlyWidgetProvider')`.
- The quick-add URI is `costly://add`.
- Pushes happen on Android only (`!kIsWeb && Platform.isAndroid`), debounced by 1s.
- Colours: surface `#1A1726`, border `#2A2638`, ink `#F4F2FA`, secondary `#A8A3B8`, lavender `#C4B1E8`, + fill `#6C43A8`.
- Flutter is `C:\flutter\bin\flutter.bat`. Analyze must be clean and the suite green. The debug APK must build after the native task.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>`. Do not push.

## Review Focus

1. **App lock turned on while figures are already on the widget:** the next push must replace them with the locked state (test in Task 2).
2. **Logout:** the figures must be cleared (test in Task 2, the signed-out case).
3. **A quick-add tap while signed out:** it must not crash, and it must open the add sheet once the shell appears after login (test in Task 3, a pending request before the shell is built).
4. **Month boundary:** a transaction at 23:59 on the last day of the previous month is not counted in this month's spend (test in Task 1).
5. **A quick-add tap while the add sheet is already open:** the stream fires again. `QuickAdd` just sets the flag, and the shell pushes once per request. Accepted.

---

### Task 1: `widgetFigures`
- Create `lib/utils/widget_figures.dart`: `class WidgetFigures { month, spent, balance }` (Strings) and `WidgetFigures widgetFigures(List<TransactionModel> txs, DateTime now, String symbol)`.
- Test `test/utils/widget_figures_test.dart`:
  - The spend counts only this month's expenses; the previous month's 23:59 is excluded.
  - The balance is lifetime income minus expenses.
  - Formatting: `Rs 42,300`, and `September`.
  - An empty list gives `Rs 0` for both.
- TDD: RED, then GREEN. Commit `feat: widget figures`.

### Task 2: `HomeWidgetSync`
- Create `lib/services/home_widget_service.dart`: `class HomeWidgetSync` with injectable `save(String key, String? value)` and `refresh()`. The defaults are `HomeWidget.saveWidgetData<String>` and `HomeWidget.updateWidget(androidName: 'CostlyWidgetProvider')`.
- `Future<void> push({WidgetFigures? figures, required bool locked})` writes `state` = `locked` / `signed_out` / `ok`, then `month`, `spent` and `balance` (null unless `ok`), then calls `refresh()`.
- Tests: `ok` writes the figures; `locked` writes the state and nulls the figures; `figures == null` gives `signed_out`.
- Commit `feat: push widget figures, hidden when locked or signed out`.

### Task 3: `QuickAdd` and the shell
- Create `lib/services/quick_add.dart`: `class QuickAdd { static final requested = ValueNotifier<bool>(false); }`.
- `MainShell`:
  - In `initState`, add a listener on `QuickAdd.requested` and run the check once after the first frame.
  - When the value is true: set it to false, then `Navigator.of(context).pushNamed('/add_expense')`.
  - Remove the listener in `dispose`.
- Tests in `test/screens/main_shell_test.dart`, using `MaterialApp(routes: {'/add_expense': ...})`:
  - A request made before the pump opens the route.
  - A request made while mounted opens it.
- Commit `feat: quick-add requests open the add sheet from the shell`.

### Task 4: `HomeWidgetUpdater`
- Create `lib/widgets/home_widget_updater.dart`, a `StatefulWidget` wrapping `child`.
- **Pushing figures:**
  - It listens to `context.read<TransactionProvider>()`, `AuthProvider` and `AppLock.enabled`.
  - It debounces 1s with a `Timer`.
  - It pushes `widgetFigures(tx.transactions, DateTime.now(), auth.currencySymbol)`, or null when not logged in, with `locked: AppLock.enabled.value`.
- **Widget taps:** it subscribes to `HomeWidget.widgetClicked` and checks `initiallyLaunchedFromHomeWidget()` once. When the URI's host is `add`, it sets `QuickAdd.requested.value = true`.
- **Platform guard:** it is a no-op off Android.
- It sits in `main.dart` between `MultiProvider` and the `Consumer<ThemeProvider>`.
- No unit test: it is a thin adapter over the platform. The pure pieces are tested in Tasks 1–3.
- Commit `feat: keep the home widget current`.

### Task 5: Native widget
- `android/app/src/main/kotlin/com/example/expense_tracker/CostlyWidgetProvider.kt`:
  - `onUpdate` builds `RemoteViews(context.packageName, R.layout.costly_widget)`.
  - When `state == "ok"` it shows the figures.
  - Otherwise it hides them and shows `status`: "Costly is locked" or "Open Costly to sign in".
  - The root's click is `HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)`.
  - The + click is the same with `Uri.parse("costly://add")`.
  - `appWidgetManager.updateAppWidget(id, views)` for each id.
- `res/layout/costly_widget.xml`: a horizontal `LinearLayout` with the `@drawable/costly_widget_bg` rounded surface. On the left, a vertical stack: `month` (lavender, 11sp), `spent` (ink, 20sp bold), `balance` (secondary, 12sp), plus a hidden `status` TextView. On the right, a 40dp purple circle `add` with "+".
- Add `res/drawable/costly_widget_bg.xml` and `res/drawable/costly_widget_add.xml` (shapes).
- `res/xml/costly_widget_info.xml`: `minWidth 180dp`, `minHeight 40dp`, `targetCellWidth 3`, `targetCellHeight 1`, `resizeMode horizontal`, `updatePeriodMillis 0`, `widgetCategory home_screen`, `initialLayout` and `previewLayout` set to `@layout/costly_widget`, `description @string/costly_widget_description`.
- `res/values/strings.xml`: add `costly_widget_description` (create the file if missing).
- Manifest: add a `<receiver android:name=".CostlyWidgetProvider" android:exported="false">` with the `APPWIDGET_UPDATE` filter and the `android.appwidget.provider` meta-data.
- Verify: `flutter build apk --debug`. Commit `feat: Android home-screen widget`.

### Task 6: Docs
- Add a **Home-screen Widget** section to `CLAUDE.md`, and mark F done in the handoff. Commit.
