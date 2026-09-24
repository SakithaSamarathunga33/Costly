# Home-screen widget

Date: 2026-09-25
Status: approved by the owner. Content, quick-add and size were chosen in
chat; the plan and implementation were pre-approved.

## What it is

One small, horizontally resizable Android widget (3×1 by default).

- It shows:
  - the current month's name
  - **this month's spend**
  - the **lifetime balance**
- A round **+** opens the app straight into the Add expense sheet.
- Tapping anywhere else opens the app.

## Decisions

- **Privacy:** while app lock is on, the widget shows "Costly is locked"
  instead of the figures. Otherwise the balance would sit on the home screen,
  bypassing the lock.
- **Signed out:** the widget shows "Open Costly to sign in", so no figures
  are left over from the last user.
- **Numbers:** the same data the app shows. `widgetFigures()` is a pure
  function: spend is this calendar month's expenses; balance is lifetime
  income minus expenses. Both are formatted with the user's currency symbol
  and `#,##0`.
- **Update trigger:** a `HomeWidgetUpdater` sits under the providers and
  listens to `TransactionProvider`, `AuthProvider` and `AppLock.enabled`. It
  pushes through `home_widget` with a 1-second debounce. It runs only on
  Android.
- **Quick add:**
  - The **+** launches `MainActivity` with the URI `costly://add` through
    `HomeWidgetLaunchIntent`.
  - Dart listens to `HomeWidget.initiallyLaunchedFromHomeWidget()` and
    `widgetClicked`, and sets `QuickAdd.requested`.
  - `MainShell` consumes the request (on first build, or live while mounted)
    and pushes `/add_expense`.
  - If the user is signed out, the request waits until the shell appears
    after login.
  - App lock still covers the sheet, because the gate sits above the
    navigator.
- **Native code:**
  - `CostlyWidgetProvider` (Kotlin, extends `HomeWidgetProvider`)
  - `res/layout/costly_widget.xml` with a Midnight surface, lavender month
    label, white Geist-like numbers and the brand-purple +
  - `res/xml/costly_widget_info.xml`
  - a manifest `<receiver>`
- **Out of scope:** iOS, a larger size, and background refresh. The figures
  update whenever the app changes data or opens.

## Tests

- `widgetFigures`: month boundary, income vs expense, empty.
- `HomeWidgetSync.push`: writes the figures; when locked or signed out it
  writes no figures, only the state.
- `MainShell`: a pending quick-add request opens `/add_expense` on first
  build, and one that arrives while mounted opens it too.
- A debug APK build proves the native side compiles.
