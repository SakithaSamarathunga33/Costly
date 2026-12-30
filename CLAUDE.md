# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**Costly** is a cross-platform personal finance Flutter app (Android first; no web build, see `LocalDb`) that keeps all user data on the device: no accounts, no servers, no internet permission. It tracks income and expenses with a dashboard, transaction history, analytics, budgets, recurring transactions, savings goals, debt tracking, dark mode, transaction tags, bulk operations, on-device photos and backup files.

## Commands

### Flutter App (root)

```bash
# Run on a connected device/emulator (a flavour is required: github has the
# bank-SMS inbox, play is the Play Store build without READ_SMS)
flutter run --flavor github

# Build release APK (GitHub) / Play bundle
flutter build apk --release --flavor github
flutter build appbundle --release --flavor play

# Run tests
flutter test

# Run a single test file
flutter test test/widget_test.dart

# Lint
flutter analyze
```

### Release (CI)

Releases are triggered by pushing a version tag — CI builds a signed APK (sideload) and AAB (Play upload) and publishes a GitHub Release automatically:

```bash
git tag v1.3.0
git push origin v1.3.0
```

## Architecture

### State Management

Uses `provider` with `ChangeNotifier` providers registered at app root (`main.dart`):
- `ProfileProvider` — the one local profile (name, phone, photo, currency, country); `isSetUp` is false until the setup screens save it; `eraseAllData()`
- `ThemeProvider` — light/dark/system theme mode (dark on fresh install), persisted in SharedPreferences (`theme_mode` key)
- `TransactionProvider` — income/expense CRUD, filtering, date-range filter, rolling analytics. Derived getters are cached per `version`, which every `notifyListeners` bumps; mutate state only through the provider so the cache drops
- `CategoryProvider` — user-defined categories
- `BudgetProvider` — monthly budget limits (overall + per-category), store `budgets`
- `RecurringTransactionProvider` — recurring income/expense templates, auto-generates transactions on app open
- `SavingsGoalProvider` — savings goals with contribution tracking, store `savings_goals`
- `DebtProvider` — debt/loan tracking (owed by me / owed to me), store `debts`
- `WalletProvider` — the user's wallets, store `wallets`; creates the default wallet
- `BankProvider` — the user's own banks, store `custom_banks`
- `SmsInboxProvider` — the opt-in bank-SMS inbox (GitHub flavour, Sri Lanka only), store `sms_items`; `start()` scans at launch and on resume (see Bank SMS Inbox)

`ThemeProvider` is initialized before `runApp()` in `main()` and passed into `ExpenseTrackerApp` as a constructor argument to avoid a flash-of-wrong-theme. Every pre-`runApp` init goes through `guardedInit` (logs the error and stack, then carries on), so one failing plugin never leaves the user on the launch screen; `AppLock.init` gets one retry (`retryOnce`), then `AppLock.failClosed` turns the lock on, unless the phone has no screen lock or biometrics that could ever unlock it, and syncs FLAG_SECURE.

**Load failures are not empty data.** `ProfileProvider.loadFailed` (the profile could not be read) keeps the splash on a Retry state and makes `completeSetup` refuse, so a database that fails to open never routes to Setup and overwrites the real profile. `TransactionProvider.loadFailed` (a fetch failed and nothing has loaded) makes Home and Activity show `LoadErrorState` (`lib/widgets/feedback/load_error_state.dart`, message + Retry) with the balance masked, instead of an empty list and Rs 0. `clear()` does not mark the list loaded, so the home widget and SMS auto-add wait for a real fetch after an erase or restore. `syncToCurrentMonth` moves `selectedMonth` to the new month on fetch and when Home resumes, if the user was on the month that just ended.

### Data Layer

All user data lives on the phone. Nothing is sent anywhere, and `AndroidManifest.xml` has no `INTERNET` permission (debug builds get it from `src/debug` for hot reload). Do not add a network call without changing the promise made on the setup screens and in `docs/privacy-policy.md`.

- **`LocalDb`** (`lib/services/database_service.dart`) — one [sembast](https://pub.dev/packages/sembast) file, `costly.db`, in the app support folder. `kLocalStoreNames` lists every store: add a new one there or erase and backup will miss it. Records are the models' `toMap()`; dates are `toIso8601String()` strings so a backup is plain JSON. `database_service.dart` re-exports sembast because its store methods are extensions.
- **`kLocalUserId`** (`'local'`) — there is one user. Records keep a `userId`, and services still take it, so nothing above them changed when accounts went away.
- **Services** — all storage logic lives here; providers call these services: `TransactionService`, `CategoryService`, `ProfileService`, `BudgetService` (doc ID: `{userId}_{yyyy}_{mm}`), `RecurringTransactionService`, `SavingsGoalService`, `DebtService`, `WalletService`, `BackupService`, plus `NotificationService` — singleton wrapping `flutter_local_notifications`; daily scheduled reminders + instant budget alerts.
- **`LocalPhotos`** (`lib/services/local_photos.dart`) — receipts, the profile photo and the user's own icons and bank logos, in `receipts/`, `avatars/` and `pictures/` (`kPhotoFolders`: backup, restore and sweeps loop over it) under the support folder. Records store a relative name (`receipts/abc.jpg`, in the old `receiptUrl` / `profilePicUrl` fields), never a full path, because a restore can land on another phone. `init()` must finish before a photo is drawn; `main()` does that. Tests use `LocalDb.useDatabase` with sembast's in-memory factory and `LocalPhotos.useRoot`.

### Setup, Backup & Erase

`SetupScreen` (`/setup`, `lib/screens/setup_screen.dart`) is the first run: the splash sends the user there until `ProfileProvider.isSetUp`. Four steps: the data stays on this phone, the country (required; suggests the currency), keep a backup (no one can recover it), then name, currency and an optional App lock. The first step also offers **Restore from a backup**, which is how data reaches a new phone.

`lib/screens/data_actions.dart` holds the three flows Profile → **Your data** runs:

- **Back up** — `BackupService.createBackup` writes `costly-backup-yyyy-MM-dd.zip` (`costly-backup.json` with every store, plus the photos) to the temp folder and hands it to the share sheet. It is not encrypted, and the dialog says so. `deleteStatements()` sweeps leftover zips, plus the private copies `share_plus` and `file_picker` make, at start-up and after an erase or restore.
- **Restore** — `BackupService.restore` replaces everything. Back up and Restore both ask for App lock when it is on. The file is untrusted input: every record is parsed with its real model before anything changes (a bad one would otherwise crash each screen that loads it), dates must fall in 1900-2200 and numbers within ±1e12, zip entries are size-capped and CRC-checked, photo names must match `kPhotoNamePattern`, and every `userId` is rewritten. Photos unpack to a staging folder first, then records swap in one transaction. Transaction `type` must be income / expense / transfer and amounts must not be negative; the manifest is capped at 16 MB and the unpacked total at 1 GB. A bad file changes nothing and raises `BackupException`. The record swap writes a restore marker in the same transaction; `LocalPhotos.init` finishes moving the staged photos when it finds the marker (the app died between the swap and the move) and otherwise deletes the staging folder. `replaceAllFrom` is safe to re-run over a half-finished move: a folder whose staged copy is gone has already moved in and is skipped, so staging always holds both folders (empty when the backup has none). A failed marker clear is only logged. `LocalPhotos.fileOf` refuses names that do not match `kPhotoNamePattern`.
- **Erase** — `ProfileService.eraseRecords` drops every store but `profile`, plus `receipts/` and `pictures/`. It asks for App lock when that is on, otherwise a typed `ERASE`.

After a restore or erase, the closure from `_reloaderOf` clears (awaiting `SmsInboxProvider.clear()`, which removes the auto-add mark) and refetches every provider, otherwise their screens keep showing old rows; it is taken before the first await so it runs even if the screen has gone. `applyRestore` always runs it once the records have changed; a reload that fails afterwards shows "Backup restored. Restart Costly if any screen looks out of date", never "Couldn't restore". Bump `kBackupVersion` (2 since own banks and pictures; 1 still restores) when a stored shape changes incompatibly; `_checked` is where a new store needs validating.

`TransactionService.sweepOrphanReceipts` runs after the first frame and reads only rows with a receipt: deleting a row keeps its photo so Undo can bring it back, so unreferenced photos are only removed once any Undo has long expired.

### Design System (lumen-ui)

The UI follows the Claude Design project **Finance App Redesign** — lumen-ui
**Midnight** (dark) and **Warm Minimal** (light) with the brand purple as the
only per-app identity. `docs/design/costly-redesign-prompt.md` holds the brief;
the design project's own `Flutter Handoff.md` is the token spec.

The **Moon** direction is shipped on every page, from the approved images in
`docs/design/moon/pages/` (`codex-brief.md` there has the shared rules and one
section per page). A page is open sky at the top melting into the page, then
rows straight on the page with hairlines (`OpenList`), not cards; a card is for
one thing that stands out (Next up, Monthly limit, a wallet, switches). A moon
or sky mark appears only where it carries a meaning, always lit by the exact
figure, and more light is always better. The names `Aurora*` are left from the
look it replaced; `docs/design/aurora-system/` keeps that brief and the old
icon set.

Building blocks: `AuroraHero` (`aurora_backdrop.dart`: the sky, a scrim that
keeps 75% ink at 4.5:1 over the clouds, an optional `sky` widget behind the
text, the status-bar inset, the fade into the page) for tab screens with their
own scroll view. `AuroraBackdrop` shows
`assets/images/home/moon_page_{dark,light}.webp`, Home's sky without the moon.
Pushed screens use `AppScaffold(aurora: AuroraPageHeader(…), sky: …)`
(`aurora_page_header.dart`): frosted back button and
`CircleIconButton(glass: true)` actions, the title, then a subtitle or the one
large `figure` with `figureLabel` over it and `figureCaption` under it, `room`
(share of the width the text may use beside the sky's object), `gap` and
`below`. The header stays put while `body` scrolls; it steps aside while the
keyboard is up, and is capped at 55% of the height (scrolling inside that) on
short screens or at 2x text.

`TopFade` (`top_fade.dart`) wraps a page that scrolls under the status bar
(all four tabs) and fades it out behind the clock once it has
moved. It follows scroll and metrics notifications, not a controller, which
says nothing when a list gets shorter. Its `bar` stays pinned and the rows
fade out beneath it (ref Revolut 1365871322); pair a bar with a `TopFadeInset`
sliver so focused rows stop below it. Tests read the painted fade with
`fadeAlpha` (`test/helpers_top_fade.dart`).

Sky marks: `MoonDisc` (goals, budget rows, the add sheet; `onPage` for its
violet tint off the sky), `EclipseRing` (share of debts paid) and
`PaymentOrbit` (`sky_marks.dart`), `Moonrise` (first launch), and
`Sparkline(stars: true)`, Analytics' six months as a constellation. Tests:
`test/widgets/layout/sky_test.dart`.

`docs/design/ledger-direction/` holds **Ledger**, a proposed alternative
direction (not shipped): Home as a till receipt on cool white thermal paper,
ink type, perforated receipt and ticket cards, die-cut category stickers and
purple only as a fill and a rubber stamp. `direction.md` has its rules and the
Open UI references it was planned from; `codex-brief.md` is the brief Codex
used to generate `home.png`.

`docs/design/direction-prompts/` holds six self-contained image prompts for
other Home directions (moon, horizon, dial, pocket, grove, stack), planned from
Open UI references. The unchosen concepts are not in git (size).
**Moon** (the moon wanes as the month's
budget is spent) is the chosen one: `Costly Finance
Dashboard Under Moonlight.png` (dark) and `Pastel Lavender Finance
Dashboard.png` (light). `docs/design/moon/` holds its artwork sources:
`codex-brief.md` (the image prompts), `ref-moon.png` (the approved look),
`ref-design-dark.png` / `ref-design-light.png` (the design references), the
generated layers (`moon_map.png`, `moon_map_soft.png`, `sky_dark.png`,
`sky_light.png`, `clouds_back.png`, `clouds_front.png`) and `design-vs-app.png`
and `home-motion.mp4` (a recording of the real screen).

Moon artwork in the app: the shipped WebPs live in `assets/images/home/`
(`moon_map.webp`, `moon_sky_dark.webp`, `moon_sky_light.webp`,
`moon_clouds_back.webp`, `moon_clouds_front.webp`), and the shader is
`shaders/moon.frag`, registered under `flutter: shaders:` in `pubspec.yaml`.
The page skies are `assets/images/home/moon_page_*.webp`. The moon is drawn in
two places from one code path: `MoonSky.paintMoon` / `MoonSky.paintGlow` (the
shader and the lit rim's glow, in `moon_sky.dart`) and `MoonDisc`
(`lib/widgets/layout/moon_disc.dart`), a still moon lit by a 0-1 share (budget
left, or goal progress with `waxing`). Under 36px it is a plain shape; from 36px
it uses the shader, with a glow when `glow` is set.

Tokens live in `lib/theme/`:

| File | Holds |
|---|---|
| `app_colors.dart` | `AppColors` ThemeExtension — surfaces, inks, brand, `expense` (soft red) vs `danger`, `washGradient` (balance card) and `pillGradient`, `budgetTone()`, `categoryTone()` |
| `app_typography.dart` | Geist (headings + every money figure) and Inter (body); `moneyStyle()` |
| `app_spacing.dart` | `AppSpacing`, `AppRadius`, `AppMotion`, `AppShadows` |
| `app_theme.dart` | `ThemeData` for both themes |
| `page_transitions.dart` | default route transition (fade + scale .98 → 1) |

Rules worth knowing before touching colour:

- Light mode keeps Midnight's structure but uses cool neutrals (`#F7F6FA`
  background, `#F1EFF6` secondary, `#E7E4EF` border) rather than lumen-ui's
  Warm Minimal paper, which read as brown next to the purple.
  `test/theme/app_colors_test.dart` pins the blue channel at or above the red
  one so they cannot drift warm again.
- Purple is the accent, not the language: about 90% of the interface is
  neutral (spec: `docs/superpowers/specs/2026-10-05-colour-system-design.md`).
  `primary` (#7046B8) is a **fill**, solid on the primary button, the FAB and
  the Expense quick action (`QuickActionButton(filled: true)`, a 52px circle).
  `primaryContainer` + `lavender` is the active/selected treatment: the nav
  pill, the category strip, the goal icon
  picker, the untinted `ActiveFilterBanner`, the empty-state badge. The filled
  `SegmentedToggle` (`filled: true`) is the exception: a full `primary` pill with
  white text, so it reads as one of the brand fills. Focused
  inputs keep a `primary` glow at ~28% with a lavender cursor and icon.
  `lavender` is the **ink**: violet-300 on Midnight, the brand purple itself
  on Warm Minimal. `primary` as text on dark fails WCAG AA, and
  `test/theme/contrast_test.dart` enforces that.
- No brand gradient on controls. Home's figures sit on the moonlit sky
  (`MoonSky`): Costly's signature; the In / Out figures (`InOutRow`) sit
  straight on it, and only Home's balance sheet still uses the frosted
  `GlassStatChip`. (The older `BalanceHeroCard` and `StatCard` were deleted; the
  `washGradient` token stays.) Budget bars under 80% and small avatars
  keep `pillGradient`; the splash is a brand moment.
  Untoned rows, quick actions, tag chips and the empty-state halo are neutral
  (`textPrimary` tone on `surfaceVariant`).
- Green and red only mean money. Expenses are soft red (`expense`, #B93A43 /
  #FF8A8F) with "−", income green (#13775C / #34D399) with "+", transfers
  neutral: in rows, summary totals (`InOutRow`, the Recurring net,
  Analytics totals and the expense-list headline) and the
  income-vs-expenses bars. Small currency codes stay `textSecondary`. Over budget is `danger` (#D40008 / #FF6467) plus an icon and a
  word, so a red expense never dilutes the warning. A money colour is never
  decoration: Profile rows that need a warm or cool tone use rose / teal from
  the category pool through `categoryTone`.
- Budget thresholds: purple under 80%, gold from 80%, red at 100%
  (`AppColors.budgetTone`), with a matching icon and status line.
- Dark cards use a 1px border and no shadow; light cards get a lavender-tinted
  `0 10 30 -18`.
- Popup menus (the pills' dropdowns, rows' ⋮ menus) take `popupMenuTheme` in
  `AppTheme`: `surface`, `AppRadius.md` with a `border` hairline, no tint, a
  soft shadow, opening under the button. Never style a `PopupMenuButton`
  locally. Pick-one menus (month, This / Last Month, balance period, the add
  sheet's date) build items with `menuChoice` (`lib/widgets/inputs/menu_choice.dart`):
  a lavender check and the selected state on the current choice. The split
  editor's `DropdownButton` sets the same surface and radius. Tests:
  `test/theme/menu_theme_test.dart`.
- Category tones are stored at their **Midnight** value (`kExpenseCategories`,
  `kColorPool`): ten vivid Tailwind-400 hues, one per category (purple, blue,
  orange, amber, emerald, indigo, rose, sky, pink, slate). Green stays on
  income categories and Health is rose, not red, so neither reads as money or
  a broken budget. `AppColors.categoryTone()` lowers HSL lightness by 0.22 in
  light mode (keeping saturation; mixing in black turned them grey-brown) and
  maps the pre-October-2026 pastel pool to its vivid twin (`_vividOf`), so
  saved custom categories, wallets and goals upgrade with no data migration.
  Any other colour gets a readability guard there: lightness steps away from
  the card until the glyph reaches 3:1 on its own 12% tint (built-in tones
  already pass and never move). `CategoryIcon` (colour art on the tone wash, see Icons), the grid, the
  Analytics bar and rows all route through it — never paint a stored category colour directly. The one
  exception is the colour swatches in `CategoryEditorSheet`: a swatch is a
  fill, so it shows the stored vivid value (with a dark check mark). An 11th
  rainbow bubble opens `showCustomColourSheet` (`custom_colour_sheet.dart`):
  an HSV saturation/brightness box and a hue bar, each claiming the pointer
  with an `EagerGestureRecognizer` so a drag never moves the sheet, with
  slider semantics and arrow keys; any ARGB value can be saved. Its icon
  picker (`CategoryIconPickerGrid`) uses the grid-tile style in the chosen
  tone: square tiles filling the cell, each key's colour art (glyph fallback), a ring on the selection.
  `test/theme/contrast_test.dart` holds every pool glyph (still drawn as the fallback and wherever art is missing), and a sweep of
  picked hues, greys, near-white and near-black, at 3:1 on its 12% tint.

Motion tokens: `AppMotion.fast/normal/smooth/premium/cinematic` with
`standard` (easeOutCubic), `morph` (easeInOutCubic) and `entrance`
(easeOutQuart). `AppMotion.of(context, d)` collapses to zero under
`MediaQuery.disableAnimations`, which also turns off the
chart sweeps, the moonrise and count-ups.

### Splash

`CostlySplashScreen` (`lib/screens/splash_screen.dart`) is the first moment of
Home's night, from `docs/design/moon/splash/` (`codex-brief.md`, `splash.png`; `splash-motion.mp4` films the real screen).
**The moon is the loading bar**: no bar, spinner or percentage. It opens as a
crescent, `litFor` grows its light through the 1900ms `_intro` and creeps on
(`_wait`) while a slow load lasts, and only `_ready` fills it, so a full moon
always means everything has loaded. Before setup the moon sets behind the
clouds instead of gliding, because step 1 has its own `Moonrise`.

**Hand-over: one thing at a time**, all on the next route's own clock.
`_restMs` (180): the full moon stands still while the next screen is built.
`_glideMs` (800): the words fade and the moon glides to `MoonSky.moonRect`,
alone. `_fadeMs` (360): `_Arrival` fades Home in as one still picture
(`SnapshotWidget`). Home stays under a muted `TickerMode` until then, and what
would move reads it: `MoonSky`, `MoonHero`'s count-down and `Moonrise` wait,
`StaggeredColumn` / `FadeSlideIn` / tile entrances decide once, when first built,
to stay still. Home's boot (goals, debts, recurring bookings, report) runs 1.8s
after arrival, when its moon has come to rest; the splash reads categories and
budget itself (`HomeDashboard.primedUserId`). A new route's first frame is
offstage and its animation reads as completed there: check `route.offstage`.
The splash's own route is `_fadeRoute`, never `_slideUpRoute`, which would lift
the moon off its mark as Home comes in; and `generateRoute('/')` returns null,
because Flutter asks for `/` before `initialRoute` and a page there was a hidden
second splash that loaded everything twice (`test/routes_test.dart`).

The hand-over is invisible because it is Home's own moon: `_SplashPainter`
draws through `MoonSky.paintStars` / `paintHalo` / `paintGlow` / `paintClouds` /
`paintMoon`, full as Home's is when it opens, ending at `MoonSky.openingTurn`
and `openingCloudShift`. Change those in one place only. The sky behind is
`assets/images/home/moon_splash_{dark,light}.webp`; the mark is the left 35% of
the logo artwork, clipped, with "Costly" set in Geist beside it. If the shader
has not loaded only the moon is missing.

It follows the app's theme. Android's launch colour before it is
`splash_background` (`values` / `values-night`, the two page backgrounds). The
splash owns the cold-start transactions fetch
(`TransactionProvider.fetchTransactions` runs during init); Home skips its own
fetch when `hasLoaded`, so a cold start reads the collection once. The exit is
triggered by loading finishing, never by a timer; the status line turns from
"Loading your finances" to "Almost ready" after 3.5s and never claims data is
secured. A profile that cannot be read dims the page back to a crescent
(`_dimmed`) with `LoadErrorState` and Retry, which builds it up again. Under reduced motion nothing grows, drifts or glides: the page
shows, then Home fades in. Tests: `test/screens/splash_screen_test.dart`.

### Fonts

**Geist** is bundled in `assets/fonts/` (SIL OFL 1.1, four weights) and declared
in `pubspec.yaml`; it carries headings and every money figure. **Inter**
(SIL OFL 1.1; Regular / Medium / SemiBold, the only weights the type scale uses)
is bundled the same way for body text, so there is no `google_fonts` dependency
and no runtime font fetch. Money always uses
`FontFeature.tabularFigures()` — `AppTypography.moneyStyle()` and
`FinancialAmount` apply it for you. `FinancialAmount` works in whole cents:
with `showDecimals: false` it rounds like every other total (30,589.50 shows
30,590, as Analytics and Home do), and 12.999 is 13.00
(`test/widgets/money/financial_amount_test.dart`). Charts drawn with
`Sparkline` hold each curve segment between its two points (`sparklinePath`),
so a flat run before a jump never dips under zero
(`test/widgets/charts/sparkline_test.dart`). Its optional `onScrub` lets a
horizontal drag inspect the line, after Revolut's graph drag (Open UI
reference 1667894422, with Family's 1644004465): the nearest point
(`sparklineIndexAt`) gets a guide line, a glowing dot and a haptic tick, and
the caller swaps its header while the index is set (null on release). Home's
`AuroraBalance` shows that point's balance with "On Wed, 16 Dec" in place of
"Total balance" (never while the balance is hidden); Analytics' Expenses and
Income tabs show that month's total with "October 2026" as the caption
(`_figureFor`). Only labels that are always on screen change, so nothing moves
under the finger.

### Receipts & Split Bills

`TransactionModel` has two optional fields, left out of `toMap` when null: `receiptUrl` and `splitId`.

- **Receipts:** the Receipt row in the Details sheet picks a photo at 1600px / quality 70. The add and edit screens store it on **Save** through `uploadReceiptOrNull` and `LocalPhotos.save`, which never throws; a failed save still keeps the transaction, with a warning toast. Removing a receipt clears the field; the file goes in the next start-up sweep.
- **Split bills (new expenses only):** **Split this bill** in the Details sheet swaps step 2's category grid for `SplitEditor`. `splitIsValid` needs 2+ parts summing to the total to the cent. `addSplitExpense` writes N linked expense rows in one batch that share `splitId`, title, date, notes, tags and receipt, so budgets, analytics, search and the PDF need nothing special. Tiles show a "Split" chip. Deleting a part from the edit sheet or by swipe asks **This part** or **Whole bill** (`showSplitDeleteChoice`); the swipe asks in `confirmDismiss`, so a cancel keeps the row. Undo restores `splitId` and receipt.
- Both add sheets save through `AddExpenseScreen.submitNew`.

### Home-screen Widget (Android)

One 3x1 widget, resizable horizontally: this month's spend and the lifetime balance on a Midnight card, plus a brand-purple **+** that opens the Add expense sheet.

- **Dart side:**
  - `widgetFigures()` (`lib/utils/widget_figures.dart`) formats the numbers from `TransactionProvider.allTransactions`. Never use `.transactions`, which is month-filtered.
  - `HomeWidgetSync` (`lib/services/home_widget_service.dart`, `home_widget`) writes `state` / `month` / `spent` / `balance` and calls `updateWidget(androidName: 'CostlyWidgetProvider')`; a push identical to the last successful one is skipped. When a fetch failed and nothing is loaded (`TransactionProvider.loadFailed`, say after an erase), `decideWidgetPush` takes the figures down at once rather than leave the old balance up.
  - `state` is `ok`, `locked` (app lock on) or `signed_out` (setup not finished), and only `ok` carries figures, so a locked phone never shows a balance on its home screen.
  - `HomeWidgetUpdater` (`lib/widgets/home_widget_updater.dart`, wrapping the app under `MultiProvider`) listens to transactions, auth and `AppLock.enabled`, and pushes 1s after the last change. Android only.
- **Quick add:** the **+** launches `MainActivity` with `costly://add`. `HomeWidgetUpdater` turns that into `QuickAdd.requested`, and `MainShell` pushes `/add_expense` when it sees it, on first build or live, so a cold start still lands in the sheet.
- **Native side:** `CostlyWidgetProvider.kt` (extends `HomeWidgetProvider`), `res/layout/costly_widget.xml`, `res/xml/costly_widget_info.xml`, and two drawables, all registered as a `<receiver>` in the manifest. Keep Android string resources free of bare apostrophes; aapt rejects them.

### Wallets & Transfers

Every account has at least one wallet. `WalletProvider.fetch` creates a default **"Main"** wallet when there are none; it cannot be deleted and owns every row whose `walletId` is null (rows from before wallets existed). There is no backfill: null always means the default wallet.

- **Limit:** at most `kMaxWallets` (10, the default included; `wallet_provider.dart`). `WalletProvider.add` throws `WalletLimitException` past it and `canAdd` gates the Wallets screen's FAB, which shows a toast instead of the editor; the screen shows "N of 10 wallets". A restored backup with more keeps them all, only adding stops.
- **Model:** `wallets` collection (`WalletModel`: name, `icon` = a `kIconPool` key, `color`, `openingBalance`, `isDefault`, optional `bank` = a `kSmsBanks` key and `account` = 1-4 last digits; `fromMap` drops unknown banks, `copyWith` takes `WalletModel.keep` so `null` unlinks). `TransactionModel.walletId`, `toWalletId`; `RecurringTransactionModel.walletId`.
- **Transfers:** one row, `type 'transfer'`, `walletId` = from, `toWalletId` = to, `category 'Transfer'`. Every income/expense total filters on type and ignores them; running balances use `TransactionModel.signedAmount` (income +, expense −, transfer 0). Shown with `MoneyType.transfer` (no sign). `/transfer` (`TransferSheet`) creates and edits them; `EditTransactionScreen` hands transfer rows to it. It uses the add sheet's centred `AmountInput` and pinned `AmountKeypad` (ref Fold 1158667641); every error (refused key, no amount, same wallet, a failed save) shows under the figure, never as a toast. From sits over To in one card with a swap button on the line between them (the wallets cross over); each side shows its balance and, once an amount is typed, what it becomes (`walletBalances` without the row being edited), masked while `hide_balance` is on, absent until transactions have loaded, and held still while saving so the new row is not counted twice under the closing sheet. A move that leaves From below zero (or already there) is allowed: its after-balance turns `warning` and a live line under From says "Main will go / stay below zero" (never while balances are hidden). A swap or a new wallet is announced ("From Cash, to Main"), and an error scrolls the figure back into view. The keypad steps aside while the phone's keyboard is up for the note, and scrolls with the page under 400dp of sheet (`_kPinKeypadFrom`: landscape, split screen); both wallets must stay in view at 360x640 (To's name at least, while the below-zero line shows). `AmountInput` pads its sides and keeps full width with or without an error, so its focus ring never cuts through the currency or decimals (`test/widgets/inputs/amount_input_test.dart`). The date pill reads "Date: Today" through `DetailPill.semanticLabel`. Tests: `test/screens/transfer_sheet_test.dart`.
- **Balances:** `walletBalance()` (`lib/utils/wallet_balance.dart`) = opening + income − expenses − transfers out + transfers in. The app total is `lifetimeBalance + WalletProvider.totalOpeningBalance`; Home's hero, `balanceSeries`, `balanceChangePercent` and the home widget take `openingBalance`.
- **UI:** the add/edit sheet's "Paid from" wallet pills (step 2, pinned over Save) and the recurring form's picker appear only with more than one wallet (`showWalletPicker`); the last-used wallet is `last_wallet_id` in SharedPreferences. `/wallets` (`WalletsScreen`) has the total balance as the header figure over a thin bar of true shares (`_ShareBar`), one card per wallet (`BankLogo` or its tone tile, account digits, Default chip, delete button; past 1.3x text the balance moves under the name), "N of 10 wallets", and Transfer with a round + pinned at the bottom; it adds and edits through the category editor sheet's optional amount field. Any wallet but the last can be deleted: its rows and recurring templates move to `WalletProvider.deleteTarget` (the default, or the oldest other wallet when the default itself goes, which is then promoted) via `TransactionProvider.moveWalletRows` and `RecurringTransactionProvider.moveWalletTemplates`; a transfer that folds onto one wallet is deleted, and the confirm dialog counts those transfers. The default lives at the fixed doc id `{uid}_main`, and `fetch` demotes any extra default left by older data. Home shows `WalletsCard` (a sideways row of wallet cards) when `hasMany`. Activity's filter sheet has a Transfer type and wallet chips (`applyTransactionFilters`), and tiles name the wallet in the subtitle when there are several.
- **Out of scope:** per-wallet currencies, recurring transfers, wallets on goals or debts.

### Pay-Later Plans (Koko / Mintpay / Payzy)

A plan is a `DebtModel` row with `installments` > 0, `purchaseDate` and
`category`; `person` is the provider name. `kPayLaterProviders` is shaped
like a category list (name, `kIconPool` icon, Midnight colour) so the form
uses `CategorySelector` and the card `CategoryIcon`. Each has a `logo` (the
provider's own mark, `assets/images/paylater_*.png`) drawn in place of the
glyph. They were removed in v4.0.1 for Play's IP / impersonation policies and
restored on the owner's decision, accepting that risk; the empty state still
says Costly is not affiliated with them. No new collection. The Debts screen's third segment, **Pay later**, lists them; the
other two segments exclude them, and `totalOwedByMe` includes them.

- Money moves only on **Mark paid**: `bookInstallment` (`debts_screen.dart`)
  adds an expense in the plan's category dated today, then `recordPayment`.
  Nothing is booked on the purchase date, so the balance matches the bank and
  budgets see the monthly outflow. The add form's "First installment paid at
  checkout" switch (default on) books installment 1 straight away.
- Installment `i` is due `purchaseDate` + `i` months, clamped to month end
  (`installmentDue`). `installmentAmount` is the equal part to the cent; the
  last one takes the remainder (`nextInstallmentAmount`). Paid counts and
  settling work in cents (`paidInstallments` divides cents, `isSettled` allows
  half a cent, `recordPayment` / `addDebt` round to cents and `recordPayment`
  returns false for an unknown id, so nothing is booked), because doubles
  drifted: 15,999.50 over 4 once re-showed installment 3. `nextDue` is the
  next unpaid date for a plan and the stored `dueDate` otherwise — alerts and
  the card read `nextDue`, never `dueDate` directly.
- Reminders: `NotificationService.syncInstallmentReminders` schedules a local
  notification at 09:00 two days before each unpaid due date
  (`installmentReminderTime`) and is idempotent, so `DebtProvider` runs it
  after every fetch, add and payment; delete cancels the plan's ids. The work
  is planned by the pure `planInstallmentReminders`: only paid or past ids are
  cancelled (scheduling an id again replaces it), and a sync with nothing
  changed since the last one this session is skipped. IDs come
  from `installmentReminderId` (FNV-1a of the doc id, from 1000 up), which is
  why `scheduleDailyReminder` cancels id 1 only, not `cancelAll()`.

### Sri Lankan Shops

`lib/utils/shops.dart` (pure Dart) lists `kShops`: 39 shops and
services (Keells, Cargills, PickMe, Dialog, Netflix, Google, ChatGPT,
Claude, Daraz, Abans…) in eight `ShopGroup`s, each with a stable `key`, a built-in expense
`category`, a brand `color` and `keywords`. `shopForText` finds a shop in a
typed title or a bank alert, matching keywords as whole words (a space may be
missing, "UBEREATS"; "SPARE" is not SPAR), longest first ("Uber Eats" beats
"Uber"), and refuses text over 1000 characters.

- **Nothing is stored.** A row's shop is read from its title through
  `shopForTitle` (cached, at most 500 titles): picking a shop sets the title
  to its name, bank alerts carry the merchant, typed titles match too, so old
  rows and SMS-added rows show their shop with no new field or migration.
- **Rows:** `TransactionTile` draws `ShopLogo` in the icon slot when its title
  names a shop (expense rows only: never income or transfers, so a "Daraz refund" keeps its category icon), so Home, Activity and every list follow.
- **Add sheet:** step 2 shows a **Shops** row (`ShopStrip`,
  `lib/widgets/transactions/shop_strip.dart`) above the category grid, for
  single expenses only (not income, not while splitting): eight quick shops
  (`kQuickShops`) and **More**, which opens `showAllShopsSheet` (every shop
  by group, searchable by name or keyword: "mobitel", "food city"). A tap
  names the transaction only when the note is empty or is just a shop name;
  a typed note is never overwritten. It picks the shop's category when the
  form offers it and it differs. The form keeps the picked shop (`_shop`,
  seeded from a title that is exactly a shop name, `shopNamed`), so a note
  that only mentions one ("Lunch at KFC") selects nothing; tapping the picked
  shop again always unpicks it and empties a title that was only its name.
  Names wrap to two lines so "Uber" and "Uber Eats" stay apart at 2x text. A
  shop picked from More leads the row.
- **Logos:** `ShopLogo` (`lib/widgets/money/shop_logo.dart`) shows the brand's
  own site icon (`assets/images/shops/<key>.png`, 192px, 20 brands listed in
  `kShopLogos`; small or wrong icons were dropped) on a white tile, or the
  brand colour with `shopTileLabel` (KFC, CEB; initials like CF for longer
  names) in `shopTileInk`, black or white by the larger contrast, so every
  tile reaches 4.5:1 (a test sweeps `kShops`). A missing logo file falls back
  to the name tile (`errorBuilder`). Logos are other companies' marks, so
  they ship in the GitHub APK only: the asset folder is flavour-scoped in
  `pubspec.yaml` (`flavors: [github]`) and `showShopLogos` checks
  `appFlavor == 'github'`; the Play build shows name tiles, and the release
  workflow fails if the Play AAB ever lists `assets/images/shops/`. Costly is
  not affiliated with any of them.
- **Keywords** are brand names, never everyday phrases ("PICK ME", "NO LIMIT"
  and "CPC" were dropped): a match puts another company's mark on the row.
  Single-word brands that are also words (Dialog, Singer, SPAR) remain, so a
  title like "Dialog with the bank" still shows Dialog.
- Tests: `test/utils/shops_test.dart`, `test/widgets/money/shop_logo_test.dart`,
  `test/widgets/transactions/shop_strip_test.dart` and the `shops` group in
  `test/widgets/transactions/transaction_form_test.dart`.

### Debt Payments (ordinary debts)

Like pay-later, an ordinary debt moves money only when a payment is recorded,
never when the debt is added. `DebtProvider.payDebt` (the Record payment sheet)
books a `Paid {person} · {name}` expense for "I owe" or a `Received from
{person} · {name}` income for "Owed to me", category `Other`, dated today, in
the default wallet (`walletId` null). `_bookWithPayment` records the payment
first, so a failed payment leaves nothing booked and a retry cannot book twice;
if the transaction then fails the payment is taken back off and the sheet shows
`TransactionProvider.error`. The amount is capped at `remainingAmount`. Payments made before this change
were never booked and are not backfilled. Tests: `test/providers/debt_pay_debt_test.dart`.

### Country

`UserModel.country` (a `kCountries` code, `lib/utils/countries.dart`) is asked on
setup's second step and changed at Profile → Country, both through
`CountryList`. It only decides what is offered: `currencyForCountry` suggests
setup's currency (changing it later never touches amounts) and
`ProfileProvider.inSriLanka` gates everything Sri Lankan about banks. A profile
from before it was asked is settled once at load (`_withCountry`): rupees, or
ever having had the `sms_enabled` pref, means `LK`; otherwise it stays "Not
set", which counts as elsewhere. Never infer the country from the currency or
the inbox switch anywhere else.

### Own Banks & Pictures

- **Pictures:** `pickOwnPicture` (`lib/widgets/inputs/own_picture.dart`) copies a
  chosen image (512px) into `pictures/`; its name (`isOwnPicture`) is stored where
  an icon key or a logo goes: categories, wallets, savings goals, banks. The icon
  grids start with `OwnPictureTile`. `getCategoryIcon` returns a constant
  stand-in `IconData` from `_pictureSlots` for it (release builds refuse
  non-constant ones) and `categoryArt` / `ownPicture` draw the file, so call
  sites need nothing special. `sweepOrphanPictures` clears unused ones at
  start-up: a new place that stores a picture must be added there and to the
  backup's `_checkIcon`.
- **Banks:** `CustomBank` (id `custom_<20>`, name, optional logo) is added from
  the wallet editor's "Add yours" (`showBankEditorSheet`) and stored in
  `WalletModel.bank` like a `kSmsBanks` key. Names are unique, built-in ones
  included. Deleting one unlinks its wallets in the same transaction. Their SMS
  are never read. Always draw a bank with `BankLogo` and name it with
  `bankLabel(context, key)`. Outside Sri Lanka the editor lists only these.
- Tests: `test/services/own_banks_and_pictures_test.dart`.

### Bank SMS Inbox (GitHub flavour, Sri Lanka only)

The provider starts with `allowed: false`; `_smsInboxFor` (`main.dart`) follows
the profile and calls `setRegion`. Outside Sri Lanka `supported` is false: no
scan, no Profile tile, no Home card. Leaving the country calls `disable()`, so
returning needs a new opt-in and never books a backlog. Only senders in
`kSmsBanks` (all Sri Lankan) are ever read.

Opt-in, off by default: Profile → **Bank SMS** opens `/sms_inbox`
(`SmsInboxScreen`), whose switch asks for `READ_SMS`. Only the `github`
product flavour declares it (`android/app/src/github/AndroidManifest.xml`);
`play` has no SMS permission until Play approves the "SMS-based money
management" declaration, and CI fails the bundle step if the Play AAB ever
contains `READ_SMS`. Dart gates on `smsReadingSupported` (`appFlavor ==
'github'`).

- **Reading:** `MainActivity`'s `costly/sms` channel: `requestPermission` and
  `readSince({since, prefixes})`, which queries the inbox off the main thread
  and drops every sender not starting with a `kSmsSenderPrefixes` entry, so
  people, app OTPs and promotions never reach Dart. A revoked permission
  (`denied`) switches reading off. No
  background receiver: `SmsInboxProvider.start()` scans at launch and on
  every resume (`AppLifecycleListener`), from `sms_scanned_until`
  (SharedPreferences; 30 days back the first time).
- **Parsing:** `parseBankSms` (`lib/utils/sms_parser.dart`, pure Dart) knows
  BOC, HNB (alert and credit), Pan Asia (`PABC ALERTS`) and Commercial Bank (`COMBANK`: card purchase, ATM withdrawal, account credit; 12-hour times, any currency) formats, plus a
  cautious fallback (known bank sender + amount + exactly one past-tense
  debit or credit word, nothing like "credit card", "due" or "offer"). Anyone
  can send an SMS under a bank's sender id, so the text is untrusted: bodies
  over 1000 characters are refused before any regex (ReDoS), OTP / PIN
  wordings and declined payments (`_declined`) are dropped, and `_title` caps titles at 60 characters and swaps
  any with a 4+ digit run for the shop named in it ("OPENAI *CHATGPT SUBSCR +1415…" is ChatGPT) or else "<bank> debit". `kSmsBanks` maps sender keys to names. New
  formats: add a fixture from a real alert to `test/utils/sms_parser_test.dart`
  first, with the account digits and balance changed, and a body date near the
  fixture's arrival time.
- **Inbox:** `sms_items` store (`SmsItem`, id `smsItemId` = arrival ms + an
  FNV-1a hash of sender and text, so a rescan never duplicates, also after a
  restore on another phone; status pending / added / ignored). Each scan
  prunes in the same transaction: ignored / added items older than 90 days go,
  and pending is capped at 500 (oldest by arrival first). `fromMap` is
  strict (known bank, amount > 0, 3-letter currency, title ≤ 60, account ≤ 4
  digits, id pattern) because restored backups are untrusted, and
  `SmsInboxService.getAll` skips a bad record instead of failing. Only parsed fields are
  kept, never the SMS text. Add opens `/add_expense` with `item.toDraft()` as
  the route argument: `TransactionForm.draft` fills title, amount, date and
  note without making it an edit. A charge in another currency (HNB card
  alerts in USD) is converted at the user's own rate: the first such Add asks
  "1 USD in LKR" (`askFxRate`, `lib/widgets/inputs/fx_rate_sheet.dart`) and
  `FxRates` (`lib/utils/fx_rates.dart`, pref `fx_rate_<FROM>_<TO>`) remembers
  it; closing that sheet opens nothing. The inbox pushes an `SmsDraft` (draft
  + `ForeignCharge`), the note says "Charged USD 5.00", and the add sheet shows
  "USD 5.00 at 300 · Change rate" under the amount; a new rate is saved and
  converts the amount again (to the cent) unless the user typed over it. A
  rate whose result is under a cent or past the keypad's nine digits
  (`kMaxConverted`) is refused, and "0,0033" reads as a decimal comma. Costly has no internet, so it never
  fetches a rate. The sheet pops with its
  `TransactionFormResult`; the inbox then marks the item added and remembers
  the wallet per bank account (`sms_wallet_<bank>_<account>`). Swipe ignores
  with Undo; the write happens in `confirmDismiss`, so a failed one snaps the
  row back. `clear()` / `disable()` bump a generation so a scan already in
  flight does not write afterwards, and a future-dated SMS never moves
  `sms_scanned_until` past now. The list is `ListView.builder`. `alreadyBooked` flags a same-day, same-amount match. Add / ignore
  run with the screen's context: a row's own is unmounted by the time they
  finish. Home shows `SmsInboxCard` while items are pending.
- **Moves between own wallets:** a debit alert in one linked wallet and a
  credit of the same amount, same day and currency in another is the user's
  own money moving, so it is one transfer, never an expense plus an income.
  `transferMatch` (`lib/utils/sms_auto_add.dart`) pairs it with exactly one
  pending alert or booked row (two candidates = no match); `bookTransfer`
  writes the transfer, or turns the already-booked leg into it, and clears
  both alerts. Auto-add does this with auto-addable alerts and `#sms` rows
  only (a hand-entered row is never rewritten); a manual Add asks first
  ("Move between your wallets?" → Book as transfer, or add as expense /
  income). Both accounts must be wallets linked to their bank (with account
  digits when they share a bank); a move to an unlinked account or cash stays
  an expense. Tests: the `transferMatch` group in
  `test/utils/sms_auto_add_test.dart` and the transfer case in
  `test/widgets/sms_auto_adder_test.dart`.
- **Ignore all:** the list header's button (2+ pending) ignores every pending
  item in one `setStatusMany` transaction; the toast's Undo is `restoreAll`.
- **Wallet bank links:** the wallet editor (`showCategoryEditorSheet(...,
  bankLinking: true)`) offers Cash / purse or a bank plus optional account
  digits (kept only with 3+ digits, last 4 stored); picking a bank names an
  unnamed wallet after it. Linked wallets draw `BankLogo` on the Wallets
  screen, `WalletRow` (Home) and the wallet picker (`WalletOption.bank`).
- **Auto-add** (opt-in, `SmsInboxProvider.setAutoAdd`, pref `sms_auto_since`
  = when it was turned on): `SmsAutoAdder` (`lib/widgets/sms_auto_adder.dart`,
  wraps the app in `main.dart` like `HomeWidgetUpdater`) books pending items
  into their wallet with tag `#sms` (`kSmsAutoTag`) and one summary
  notification (id 4). Rules in `lib/utils/sms_auto_add.dart`:
  `walletForAlert` (same bank; account digits matched by suffix, 3+; an
  alert without digits only for a bank's single wallet, and so for one naming
  a card (`SmsItem.card`): a card's number is not its account's, so it proves
  a match, never a mismatch; ambiguous = none)
  and `canAutoAdd` (pending, dated after `sms_auto_since`, `confident` i.e.
  a known format not the fallback, home currency, at most the home
  currency's ceiling (`autoAddCeiling` over `kAutoAddMaxByCurrency`: LKR 100,000, INR 30,000, JPY 75,000,
  500 for USD / EUR / GBP and any other), not dated more than a day ahead, not
  `alreadyBooked` — which also counts same-day same-amount transfers; checked
  through `BookedIndex`, a (type, day, cents) set cached per provider
  `version` by `bookedIndexOf`). Because anyone can send an SMS under a bank's
  sender id, it is bounded: the amount ceiling, `kAutoAddDailyCap` 20 a day,
  every booking tagged and announced (the summary notification is sent in a
  `finally`, and nothing is booked while notifications are off: items stay
  pending). Turning auto-add on asks for notifications
  (`SmsInboxProvider.turnOnAutoAdd`) and stays off with a toast if they are
  refused; scans only check (`NotificationService.notificationsAllowed`) and
  never prompt. A body date more than a day from the SMS arrival is not trusted
  (the item takes the arrival time and is not confident), and impossible dates
  are rejected rather than rolled over. It waits while `SmsInboxProvider.loaded` is false
  (`clear()` sets it, and `_reloaderOf` clears the inbox first) and while
  transactions are loading, so an erase or restore never compares against an
  empty list. It re-reads each item just before booking, stops at the first
  failed write and retries after `kAutoAddRetryAfter`. The mark moves to now
  on Undo of an ignore and when a wallet's bank link changes; `disable()` and
  `clear()` turn auto-add off, so a backlog is never booked in bulk.
  Tests: `test/utils/sms_auto_add_test.dart`, `test/widgets/sms_auto_adder_test.dart`.
- **Logos:** `BankLogo` (`kBankLogos`, `assets/images/banks/`, the banks'
  own site icons, fitted whole on white since many are wordmarks); banks
  without a usable icon (Cargills Bank) show their initials.
- Tests: `test/utils/sms_parser_test.dart`,
  `test/providers/sms_inbox_provider_test.dart`,
  `test/screens/sms_inbox_screen_test.dart`.

### Transaction Tags

`TransactionModel` has a `List<String> tags` field stored as an array. Tags are added via `TagInputField` (lib/widgets/tag_input_field.dart), reached from the Tags detail pill in the add/edit sheet. In `transactions_history.dart`, tapping a `#tag` chip on a transaction tile sets `_tagFilter`; an `ActiveFilterBanner` appears at the top of the sheet.

### Accessibility

- **`Tappable`** (`lib/widgets/feedback/tappable.dart`) is the one tap target:
  semantic `onTap` / `onLongPress` / `customActions`, a visible focus ring,
  Enter / Space, pointer cursor and a hit area of at least `minSize` (48; use 44
  or 32 only for dense controls). Do not write `Semantics(excludeSemantics) +
  GestureDetector`: it hides activation from assistive tech. `InkWell` is fine
  (it is focusable). Gestures with no visible alternative (swipe, long press)
  need a screen-reader action or a visible button: `TransactionTile` takes
  `onSelect` / `onDelete`, the Wallets screen's `_WalletCard` has a delete button.
- **`AppSwitch`** (`lib/widgets/inputs/app_switch.dart`) is announced as a
  switch (on/off) and takes a `label`; pass one unless a `MergeSemantics` row
  already names it. It is focusable with the same ring as `Tappable`, and
  Enter / Space flip it (`test/widgets/inputs/app_switch_test.dart`).
- `InkWell` rows show keyboard focus through the theme's `focusColor` (ring
  at 20% light / 28% dark) and `hoverColor`. Pickers whose choice is only a
  check icon (currency, wallet, Lock after) mark rows `selected`. A
  transaction row's label ends with its tags, and each tag is a "Filter by
  #tag" action (the chips themselves are visual). Sheet titles
  (`AppSheetSurface`) and Setup's step heading are headers; the step heading
  is a live region.
- Money fields outside the keypad use `moneyController()`
  (`lib/utils/money_input.dart`), a controller that keeps two decimals
  (`AppTextField` takes no input formatters): split parts, debt amounts and
  payments.

Large screens keep their forms and sheets in sibling files: `debt_forms.dart`,
`recurring_form.dart`, `savings_goal_forms.dart` (`AddGoalForm`,
`ContributeForm`), `profile_actions.dart` (Profile's sheets and PDF export),
and `transaction_form_categories.dart` / `transaction_form_details.dart`
(`part` files of `transaction_form.dart`, with extensions that call
`setState`).
- **Text scale** is clamped to 1.0-2.0 in `main.dart` (WCAG 1.4.4).
  `test/widgets/text_scale_overflow_test.dart` and the 2x variants in
  `test/screens/screen_layout_test.dart` fail on any RenderFlex overflow, so
  fixed-height boxes must grow with `MediaQuery.textScalerOf`, and rows that can
  run out of width should `Wrap` or shrink their amount (`FittedBox`).
- Money is always signed or worded, never colour alone; every control has a label.
- Avatars and receipts go through `avatarImage()` / `receiptImage()`
  (`lib/utils/image_url.dart`), which read the file from `LocalPhotos` and
  decode it with `ResizeImage` at 160px / 1200px.

### Icons

All icons come from `material_symbols_icons` (`Symbols.*`), not Flutter's
built-in `Icons.*`. The rounded style is used everywhere (`Symbols.<name>_rounded`).
Material Symbols is a variable font, so outlined vs filled is the `fill` axis
rather than a separate constant — `GlassBottomNav` animates `fill` 0 → 1 for
the active tab. Weight 500 / optical size 24 are set once in `AppTheme._build`
(`iconTheme`, and again in `appBarTheme` because AppBar ignores the global one).

`main()` calls `MaterialSymbolsBase.forceCompileTimeTreeShaking()`: the package
ships three ~10 MB variable fonts and the build tools only tree-shake a font
that is referenced somewhere, so without it the two unused styles ship whole.
Release build output should show all three fonts reduced by ~98-100%.

**Category icons are colour art, not glyphs.** `assets/icons/<key>.webp`
(42 files, 256px WebP with alpha) are Costly's own "moonstone" set, made for
the Moon direction: each a pearl part plus one calm accent hue, lit from the
upper left, always whole with nothing outside its outline.
`docs/design/moon/icons/` holds the sources: `codex-brief.md` (style, the list
of icons and its corrections), `sheet-1.png` to `sheet-5.png` (3x3 grids on a
transparent background; sheet 1 is the approved style anchor) and
`make_icons.py`, which cuts every sheet present, cleans its edges, gives all
icons the same colour grade and writes the WebPs (needs Pillow, numpy, scipy);
never edit a WebP by hand. They need no credit; the soft-3D
set they replaced is still in `docs/design/aurora-system/icons/`. `kIconArt` (`constants.dart`) maps each
`kIconPool` glyph to its WebP, first key winning (`local_grocery_store` shares
`shopping_cart`'s glyph, so it has no file), and `categoryArt()` draws it
decoded at display size. `CategoryIcon`, the add sheet's category grid and
strip, and `CategoryIconPickerGrid` call it and fall back to the glyph, so any
widget handed a pool icon shows the art with no call-site change; app chrome
and wallet tiles stay Material Symbols. The art keeps its own colours: the
category colour still washes the tile and drives the bars.
Never draw a pool icon with a bare `Icon(...)`: use `CategoryIcon`, or
`categoryArt(...) ?? Icon(...)` where the tile is custom (Manage categories
sheet, the savings goal names and picker), or the art silently never shows. To add an icon: add the `kIconPool` key, draw it in the same style on a sheet, list it in `make_icons.py` and run that from the repo root.

Custom-category icons are stored as the **string keys** of
`kIconPool` (`lib/utils/constants.dart`), not as codepoints — changing icon
library means editing only the right-hand side of that map, no data migration.

### Dark Mode

`ThemeProvider` stores `ThemeMode` (light/dark/system) in SharedPreferences key `theme_mode`. `MaterialApp` is wrapped in `Consumer<ThemeProvider>` and sets both `theme` and `darkTheme`. The Appearance tile in Profile opens a bottom sheet picker.

### Bulk Operations

In `transactions_history.dart`, `income_list_screen.dart`, and `expense_list_screen.dart`: long-press a transaction tile (or use the checklist action in the header) to enter selection mode. The top bar switches to count + Select All + Delete. In Activity nothing moves when selecting: the selection bar takes the pinned title's place, the header stays, dimmed and inert, and the check sits on the row's icon (`TransactionTile`), because a check column would narrow rows and wrap their tags. `PopScope` intercepts back-press to exit selection mode instead of navigating away, and a delete offers Undo in the top toast for 5s.

### Navigation

`GlassBottomNav` (`lib/widgets/glass_bottom_nav.dart`) is the app's nav: a
floating 66px pill (a 94% `surface` fill, no `BackdropFilter`: with Home's sky always moving, a live blur there was redone every frame and cost over half of it) with four tabs — **Home · Activity · Analytics ·
Profile**. At large text the active tab's label shrinks so all four tabs
still fit a 360dp phone; the active tab stays enabled and `selected` for
screen readers, inside a "Main navigation" container. Savings goals, Debts and Wallets are reached from Profile and from Home's **More** quick action (a small sheet). Scrollable screens leave `kGlassNavClearance` of bottom padding.

Switching tabs replays the transition from the design's `Home Animated`
screen, compressed from the design's 560ms to 380ms so it answers the tap
faster: the pill's leading edge runs on a fast curve and its
trailing edge on a slow one, so it stretches and settles; a light sweep crosses
it; a violet ring ripples out of the new tab; its glyph pops (1 → .72 → 1.14 →
1) and the label grows out of the icon.

`MainShell` (`lib/screens/main_shell.dart`) hosts the four tabs in a lazy
`IndexedStack`: a tab is built the first time it is shown and kept, so switching
back keeps scroll position, filters and search. Hidden tabs sit under
`TickerMode(enabled: false)`, so chart sweeps and count-ups stop off-screen.
One `GlassBottomNav` lives in the shell for the session; it reports taps
through `onSelect` and animates from `didUpdateWidget`. Tab screens change tab
through the `TabSwitcher` inherited widget (`TabSwitcher.maybeOf(context)`,
null in tests and previews). Back on a non-Home tab goes to Home, and on Home
exits. A tab that uses a back press itself (closing search, leaving selection
mode) calls `claimBack` from its own `PopScope` so the shell ignores it.

Named route navigation lives in `main.dart`'s `generateRoute()`, with four
transition styles. Each builder takes the `RouteSettings` first: pages read
their argument from `ModalRoute.of(context).settings` (the add sheet's
`SmsDraft`), and a route built without them once opened Add from SMS empty
(`test/routes_test.dart` checks every route keeps name and arguments):

- `_sheetRoute` — add / edit transaction. **Non-opaque** so the screen behind
  stays mounted and `SheetScreen` can blur it; slides up + fades over 350ms. The scrim blur (here and in `showAppBottomSheet`) is sigma 6: chart sweeps can keep animating behind it, so it re-runs every frame.
- `_fadeThroughRoute` — into the shell: `/home_dashboard`,
  `/transactions_history`, `/analytics` and `/profile` all return
  `MainShell(initialIndex: n)`. 160ms fade plus an 8px horizontal shift.
- `_slideUpRoute` — the remaining pushed screens.
- `_fadeRoute` — the splash and the setup screen.

Adding a transaction is one tap from any main screen: the Activity FAB and
Home's Add expense button both open the add sheet. Beside it sit Add income and
More, a sheet with Budget, Recurring, Savings goals, Debts and Wallets. Below them Home shows `FirstRunChecklist`
(add a transaction, set a budget, pick a currency; `hasTransaction` from
`allTransactions`, `hasBudget` from the overall limit, `hasCurrency` =
`ProfileProvider.currencyChosen`, the `currency_chosen` flag set when the user
picks one in setup or Profile). It hides itself when done or dismissed
(`first_run_checklist_dismissed`).

There is no side drawer. Home's **avatar** opens `/edit_profile`; every
other screen is reached from the nav, Profile or Home's quick actions.

`NotificationsBell` sits next to the avatar in the Home header. It shows a gold count
badge and opens a sheet of live alerts built by `lib/utils/alerts.dart` from
data the providers already hold — nothing is stored, so the list is always
current. Notification *settings* live at `/notification_settings`, reached from
Profile.

### Key Screens

| Route | Screen |
|-------|--------|
| `/splash_screen` | `CostlySplashScreen` — a crescent that fills while data loads, then glides into Home's moon; opens `MainShell` or, before the profile exists, `SetupScreen` (see Splash) |
| `/setup` | `SetupScreen` — first run only; see Setup, Backup & Erase. Step 1 is `Moonrise` (a full moon rising out of clouds) with "Welcome to Costly", "Your money stays on this phone. No account, no servers.", Get started and Restore from a backup. Step 2 asks the country (`CountryList` in a card; Continue waits for a choice). Step 3 (keep a backup) has a frosted icon and three points in a card; step 4's name, currency and App lock share one card. Step dots ("Step N of 3" for screen readers). Nothing says or hints that backups are encrypted (a test walks every step and fails on "encrypt") |

| `/home_dashboard` | `MainShell` tab 0. **Moon** layout, no card and no sheet: `MoonSky` (`lib/widgets/layout/moon_sky.dart`) behind the top of the scroll view, fading into the page. Its layers: a still sky per theme (`assets/images/home/moon_sky_*.webp`), then one painter with faint stars (dark), a halo, far wisps, the moon and front clouds. The moon is `shaders/moon.frag`: `moon_map.webp` (a flat map of the whole surface) wrapped on a sphere and turning once every 80 s (stepped by a 40ms timer, not a ticker, so an idle Home draws 25 frames a second, not 60; it stops while the app is hidden), lit so that `lit` of the disc is bright; the turn never changes the phase. The look follows the design, not a photo: a violet two-colour ramp per theme, brightest at the lit rim with a glow outside it, and a craggy shadow line from the surface's own relief. `docs/design/moon/make_map.py` mixes the map (Codex's soft shapes plus fine craters). `main` preloads the shader and pictures during the splash. The phase moves over 1.6 s from full on open and from the old value after a change, waiting for a sheet above to close. Everything stops when it cannot be seen (scrolled away, hidden tab, another route on top) and stands still under reduced motion; if the shader or a picture fails to load only the moon is missing. Header row (logo, search, bell, avatar), then `MoonHero` (`lib/widgets/money/moon_hero.dart`): "Left to spend", the figure counting down with the moon, "Rs 5,882 a day for 5 days" (today counts), "49% left" with a hairline to the moon, and the total balance with the eye (`hide_balance`). A tap on the figure opens Budget, on the balance a sheet with `AuroraBalance` and its chart. Over budget: a new moon, "Over budget by" in `danger` with an icon; at 20% left or less a gold warning icon; no budget: a full moon, the balance leads and "Set a budget" follows; hidden: a full moon, so the phase does not give the budget away. At large text the figures go below the moon. The rules are pure in `lib/utils/moon_budget.dart` (`MoonBudget`, `monthMoney`, `topParts`) and always use the calendar month, whatever month Activity shows. Below: In / Out (open the lists), Add expense with round Add income and More (Budget, Recurring, Savings goals, Debts, Wallets), first-run checklist, `WhereItWent` (one bar split by category, top three and "The rest"), `WalletsCard`, `SmsInboxCard`, Recent activity. Tests: `test/utils/moon_budget_test.dart`, `test/screens/home_moon_test.dart` (await `MoonSky.preload()` in `runAsync` to see the moon) |
| `/transactions_history` | `MainShell` tab 1, titled **Activity**. In the sky: the pinned title (shrinks as rows run under it) with frosted search, filter and select buttons (search swaps the row for the field and opens from anywhere in the list; typing goes to the first result), the month pill (last 12 months, sets `TransactionProvider.selectedMonth`; a date range from the Filters sheet replaces it, with a Clear button beside it, and picking a month drops the range; "All time" is the range `kAllTime`; the sheet's date chips open on the month being viewed, which is `range == null`, and its categories and amount ceiling come from every month; the amount slider moves over `amountSteps`, round figures packed at the low end, so its values are step positions and the label and TalkBack read the money), `InOutRow` (`lib/widgets/money/in_out_row.dart`, shared with Home; the totals follow every filter but the type, a tap on a side shows only that type, a second tap all) and "Net … · N transactions". Then the All / Income / Expenses / Transfers toggle (`TransactionFilters.typeIndex` 0-3), the tag banner and `transactionGroupSlivers`: one lazy list of rows straight on the page (`monthHeadings` adds a heading per month when the list spans several), each day under "Friday, 25 December" with its net (green only when positive) and a hairline between days, swipe to delete with Undo; tests in `test/screens/activity_screen_test.dart`; filter sheet (chips flow side by side, Reset / Apply pinned under the scrolling choices; `test/widgets/transactions/transaction_filter_sheet_test.dart`), tag filter, bulk select (the selection bar replaces the title row; the list stays still), FAB. Day headers no longer pin |
| `/analytics` | `MainShell` tab 2. In the sky: "Analytics", the frosted date-range pill (custom range picker, clear button, "Clear date range" screen-reader action), then on Expenses / Income the tab's total and the six-month constellation. The Expenses / Income / Trends toggle follows. See Analytics Screen. Tests: `test/screens/analytics_screen_test.dart` |

| `/profile` | `MainShell` tab 3. In the sky, scrolling away with the page: the avatar, name, "Saved only on this phone", Edit, and the Transactions / Budgets / Goals counts, each opening its screen. **Money tools** is a two-column grid of tiles (one column past 1.3x text), incl. Pay later and Bank SMS (On / Off). Then open rows per group: **Preferences** (App lock is a switch; the row is the control), **Your data** (Back up, Restore, Export PDF statement, Erase in red), **About** |

| `/budget_settings` | Home's moon at the top right (`_BudgetMoon`), lit by the share left with "49% left" on a hairline; "Left to spend" (or "Over budget by" in `danger`), spent of limit, then Home's "Rs X a day for N days" from the same `MoonBudget` (today counts; "1 day to go" on the last day, "N days to go" once over), and the month pill with arrows. Then the Monthly limit card with its status (icon + word) and "By category": icon, what is left and spent, a small moon at that phase (gold from 80%), the limit; Near limit / Limit reached / Over by always with icon + word (compared in cents, so exactly the limit is not over, as on Home); pinned Save, off when the month could not be read. Limits are pills ("Rs 35,000" / "No limit") that open the add sheet's amount pad (`showLimitSheet`, `budget_limit_sheet.dart`; empty = no limit), and nothing is stored until Save (ref Finma 1270242084). Tests: `test/screens/budget_settings_screen_test.dart` |

| `/recurring_transactions` | `PaymentOrbit` in the sky: a star per active payment, the next one glowing with its date. The header figure is the signed net of active templates per month, with in and out in the caption (paused ones do not count). "Next up" card (Today / Tomorrow / date; tap to edit), the All / Income / Expenses toggle, then rows with a violet switch, "Monthly · next 1 Jan" or an icon and "Paused", end date, Edit/Delete menu, tap to edit; FAB. The add / edit sheet (`showRecurringSheet`, `recurring_form.dart`) starts on "No end", the first Duration chip, says the schedule in words under the chips (`scheduleInWords`) and pins Save. "3 months" from 30 Dec is 30 Dec, 30 Jan and 28 Feb: the end date saved is the last payment before the next month would start (`lastPaymentWithin`, `schedule_words.dart`). Tests: `test/screens/recurring_transactions_screen_test.dart`, `test/screens/recurring_form_test.dart` |

| `/savings_goals` | "Rs … saved so far" (the subtitle when there are none) and a frosted + action. The featured goal is a large waxing moon lit by its progress, with its name and icon, "68% there", amounts, due date, milestone and Add money; the other goals are rows with their own small moon (tap to feature, menu to delete). Tests: `test/screens/savings_goals_screen_test.dart` |

| `/debts` | "Debts & loans". The header is about one direction, never a sum: what the user owes, or on the Owed to me tab what is owed to them, with `EclipseRing` bright for the share paid back; the other direction is one quiet line under the list. The I owe / Owed to me / Pay later toggle, then rows: a progress ring around the initials or pay-later logo, what is left, "X of Y paid", notes, a due line that always carries an icon + word (Overdue, Due soon, Due, Paid off, No due date), Record payment / Mark paid, popup Delete; amounts stay neutral ink. Tests: `test/screens/debts_screen_test.dart` |

| `/categories` | `CategoriesScreen`, from Profile → Money tools: Expense/Income toggle, a grid of tiles (three across on a phone), each its large icon on a wash of its colour: tap to edit, delete button on custom ones, a dashed New tile last. Built-ins take a new colour + icon only (name locked, transactions key on it), saved as a `custom_categories` doc with `builtIn: true` (`CategoryProvider.saveBuiltInStyle`); custom ones can be renamed or deleted. Names are unique per type (trimmed, any case, built-ins included): `CategoryProvider.nameTaken` gates the editor sheet (inline error, Save disabled, via its `nameTaken` callback) and the provider's add / update, because rows key on the name and a duplicate's delete once wiped the built-in's rows. A rename re-keys transactions, and `CategoryService` carries it to budget limits, recurring templates and pay-later plans in one transaction; a delete removes its transactions, drops its budget limit and moves templates and plans to "Other" (`lib/utils/category_dependents.dart` reloads those providers). An old custom category that still shares a name with another (saved before names were unique) is deleted or renamed alone (`keepRelated`): its rows, budget limit, templates and plans stay with the other one. `getCategoryColor` / `getCategoryIconByName` read the user's docs before the constants, and `withOverrides` merges them into `allExpenseCategories` / `allIncomeCategories` without an id, so Analytics and every tile follow. Lookup is by name, so restyling "Other" affects both types |
| `/sms_inbox` | `SmsInboxScreen` ("From bank SMS"), from Profile → Money tools → **Bank SMS** (GitHub flavour only) and Home's `SmsInboxCard`: the switches card (Read bank SMS and, while on, Add automatically to linked wallets, disabled until a wallet has a bank; short lines with the faked-SMS warning, the rest under "How this works"), then "N to review" with Ignore all (2+) and every pending alert straight on the page, built lazily: `BankLogo` (a known shop's `ShopLogo` instead on an expense), title, bank · account · time, signed amount and a purple Add pill (the whole row is the Add target; "looks already added" is read out); swipe or screen-reader action to ignore with Undo |

| `/notification_settings` | All four rows (daily reminder, its time, budget alerts, monthly report) in one card, then a sample alert in the words `showBudgetAlert` sends. Tests: `test/screens/notification_settings_screen_test.dart` |

| `/add_expense`, `/add_income`, `/edit_transaction` | Modal sheet screens over the blurred screen behind (more of it on tall phones): left-aligned title + subtitle, header **Scan** (camera receipt via `TransactionForm.scanRequested`; add sheets only), two steps in one `TransactionForm` state. **Step 1:** violet Expense/Income toggle, the large centred amount, Date menu and Details pills as two equal halves of one row (48dp; they press in, and the chevron turns up while the menu or sheet is open), "Add a note" field (the title, 100 chars), "After this: Rs X left" with Home's moon at that phase (`monthBudget`; new expenses dated this month only, absent while Home hides amounts or before the transactions have loaded), a number pad without boxes (rows always 48dp, on screens under 700dp the gaps close to 4dp instead; a disc behind a key on touch-down or keyboard focus, with a ring for focus; a key a limit refuses buzzes, shakes the figure and is announced, as does Next with no amount; the digit just typed rises into place over its slot in the one figure `Text`, and decimals not typed yet stay dim; refs Wise 1806648599, Five Cents 1539304572), Next. **Step 2:** summary pill (amount + note; tap goes back). Next and back carry the amount between the figure and the pill (`CarryFrom` in `app_animations.dart`, measured with `paintedRect`) while the rest of the step fades in; keyboard focus moves to the pill or the figure; refs Family 1522972987, Fold 1648312633. the Shops row (expenses only, see Sri Lankan Shops), "What was it for?" with a four-column category grid (the picked tile pops its art and wears a check badge, tiles press in under the finger; refs Qalta 1222287268, Honk 1409923186; or the split editor), "Paid from" wallet pills pinned over Save (2+ wallets only; they press in, the ring moves over and a change ticks). `AppButton` presses in (`PressScale`), cross-fades a new label or its spinner (Next → Save) and draws a ring outside its fill on keyboard focus. Saving shows `showSuccessOverlay`, no card: on the blurred page the amount is carried out of the summary pill (`TransactionFormResult.amountRect`) to the middle, signed in its money colour, under a purple badge whose check draws; "Expense added" and a pill in the summary pill's shape (the category's `CategoryIcon`, "Food · Today", plus the wallet when there are several) rise in after it, and leaving, the content sinks to .96 while the blur fades (refs Fold 1441611695, Family 1522972987 and 1680845157). `submitNew` removes the sheet route under it through `beforeExit`, so the sheet never shows again behind it. It closes after 1.4s (4s with TalkBack), or sooner on Back or a tap (or TalkBack's double tap), but never before 0.5s, so the second tap of a double tap on Save is not lost; every way out runs `beforeExit` once. Tests: `test/widgets/feedback/success_overlay_test.dart`, `test/screens/add_expense_save_test.dart`. Back on step 2 returns to step 1; add and edit both open on step 1. Next preselects the category last used with the same note (`categoryForTitle`) unless the user already picked one |

### Editing a Transaction

Editing does not open on the number pad: `TransactionForm` with an `initial` row
starts on `_summaryStep` (`transaction_form_summary.dart`), one line per detail:
Amount, Category, Paid from / into (2+ wallets), Date, Note, More details, Tags,
Receipt, with the Expense / Income toggle over them and Save under them. Ref Five
Cents 1373608042. A line edits only itself:

- **Amount** and **Category** open the add flow's own steps 0 and 1 without their
  other fields; Done, back or picking a category returns to the summary. The
  amount is carried both ways (`CarryFrom`); `_showOpenLine` scrolls the edited
  line into view and moves keyboard and TalkBack focus to it.
- The other lines open a sheet (`_editInSheet`, `showWalletPicker`,
  `_receiptActions`) or the date menu (`_dateMenu`, shared with the date pill).
  Done in the Tags sheet keeps a tag typed but not entered (`withTag`).
- Nothing is stored before Save changes. The Shops row is for adding only.
- A title equal to its category means "no note", so it shows as empty and follows
  a new category.

`ScrolledIntoView` (`wallet_picker.dart`) brings the chosen wallet into view in the
add sheet's pills and in the wallet list. Tests:
`test/widgets/transactions/transaction_form_edit_test.dart`.

### Analytics Screen (3 tabs)

`analytics.dart` holds the shell and shared helpers; each tab is a `part` file in `lib/screens/analytics/` (`expenses_tab.dart`, `income_tab.dart`, `trends_tab.dart`). The custom range picker's initial end is clamped to today.

- **Expenses tab** — in the sky, the total signed "−" with its period ("This month", the month viewed, or "In this range"; `_period`) and the change "from last month" in neutral ink (for the current month it compares the same days of last month, `previousMonthTotal`), over the last six months as stars (`_constellation`, read out month by month; scrub to inspect one). Then "Where it went": `CategoryBar` (shared with Home) and one row per category: icon, the name over a bar in its tone, the amount (its share after "Show %"), chevron; a row opens in place to show count, budget use and the three biggest entries, plus "See all N transactions" past three, which pushes `/category_transactions` (`CategoryTransactionsScreen`, `CategoryTransactionsArgs`): an Aurora page listing every row of that category and type in the month or range Analytics shows, newest first, tap to edit (tests: `test/screens/category_transactions_screen_test.dart`)
- **Income tab** — the same pattern in green with "+" and "Where it came from", then the income-vs-expenses grouped bars with the net figure
- **Trends tab** — one row per expense category spent on anywhere in the six months (not only this month): this month's figure, a neutral ▲/▼ chip against its 6-month average, and six bars in the category tone (`MonthBars.ramp`) with month labels; tapping opens that category on the Expenses tab
- **Category colours** — every chart reads `getCategoryColor(name, customCategories)`, so a colour changed on `/categories` shows up here with no extra wiring
- **Date range filter** — tap the month pill to pick a custom range; `TransactionProvider.setCustomDateRange()` / `clearCustomDateRange()`; filtered getters: `filteredTransactions`, `filteredTotalExpenses`, `filteredTotalIncome`, `filteredExpensesByCategory`, `filteredIncomeByCategory`

### Notifications

`NotificationService` is a singleton initialized in `main()` before `runApp()`. Uses `flutter_local_notifications` + `timezone`. Channels:
- `costly_general` — instant alerts (budget warning / exceeded)
- `costly_daily` — daily scheduled reminder (ID 1, `matchDateTimeComponents: time`)

Settings persisted in `SharedPreferences` keys: `notif_daily_enabled`, `notif_daily_hour`, `notif_daily_minute`, `notif_budget_alerts`, `notif_monthly_report`.

Monthly report: `NotificationService.showMonthlyReport` runs after Home's first fetch and after the recurring rows are booked and merged (`runHomeBoot`), so a bill booked on the first open of a month is in the report; a recurring booking that fails shows a toast. The first time the app loads in a new month it notifies last month's spending vs the month before (`monthlyReport()` in `lib/utils/monthly_report.dart`, notification ID 3); `report_last_month` stops repeats. It cannot be scheduled for the 1st in advance, since the figures only exist once the app has loaded them.

Budget alerts: `AddExpenseScreen` calls `NotificationService.showBudgetAlert` once when an expense takes the month's overall budget past 80% or 100% (`crossedBudgetThreshold` in `lib/utils/budget_alert.dart`); the switch in Notification settings gates it. The old preview card and "Send test notification" button were removed.

Android manifest has the required `ScheduledNotificationReceiver` and `ScheduledNotificationBootReceiver`.

### Insights

`buildInsights()` (`lib/utils/insights.dart`) turns data the providers already
hold into at most five ranked `Insight`s; nothing is stored, like
`buildAlerts`. Seven rules: month vs the same days of last month
(`monthTrend`, `categoryChange`), `savingsPace` and `budgetPace` projections,
`upcoming` (recurring expenses plus pay-later installments due in the next 7
days), `unusualExpense` (≥ 3× the category's 90-day median, ≥ 5 samples) and
`spendJump` (a title up ≥ 20% on last month). Transfers never count; tones are
good / neutral / watch, never red; budget pace stays silent at ≥ 80% because
the bell covers it. Ranking: watch > neutral > good, one insight per category.
Nothing shows them since the Aurora Home dropped its tip row (`RotatingTip` was removed); the Analytics Overview will reuse the list.
Spec: `docs/superpowers/specs/2026-10-05-insight-engine-design.md`.

### Recurring Transactions

`RecurringTransactionProvider.fetchAndProcess(userId)` is called from `HomeDashboard.initState()`. For each active template it books **every** missed due date (`RecurringTransactionModel.dueDatesUntil`), not just one, then advances `nextDueDate`; a template past `endDate` books what is left and deactivates. Each template's rows and its advanced `nextDueDate` go in **one batch** with deterministic ids `{templateId}_{yyyymmdd}` (`set`, so a retry or a second device rewrites the same docs instead of duplicating). It returns how many rows it created and Home merges them (`TransactionProvider.mergeBooked`) rather than refetching. Monthly templates keep an `anchorDay` so the 31st goes 31 Jan → 28 Feb → 31 Mar; older docs without it fall back to `nextDueDate.day`. Editing a template keeps its `anchorDay` and `endDate` unless the due date or duration changed. Daily and weekly steps use calendar arithmetic (`DateTime(y, m, d + n)`), not a `Duration`, so DST never shifts the day.

### Writes

Every service write goes through `committed()` in `database_service.dart`, which runs it against the database and, on failure, logs it, publishes on `WriteFailures.notifier` (the root toaster in `main.dart` shows it and the UI reconciles) and rethrows, so a caller never treats a failed write as saved. Screens with no error state of their own wrap the call in `attemptWrite` (`lib/utils/attempt_write.dart`), whose specific toast replaces the general one. Multi-row writes use one sembast transaction, so they land whole or not at all.

### App Lock

Optional, off by default (`app_lock_enabled`). `AppLock` (`lib/services/app_lock_service.dart`, `local_auth`) holds the setting in a `ValueNotifier`; `AppLockGate` (`lib/widgets/app_lock_gate.dart`) sits in `MaterialApp.builder` and covers everything on launch and after `AppLock.grace` in the background (Profile → Lock after: immediately / 1 min default / 5 min; `app_lock_grace_seconds`). Pauses caused by the system prompt itself (`AppLock.prompting`) do not count. Turning the lock off also needs a passed check. There is no way past the lock screen by design; if the phone's screen lock is removed, `AppLock.init` turns the lock off rather than trap the owner out. While it is on, `MainActivity` sets `FLAG_SECURE` through the `costly/secure` channel, so Recents and screenshots show nothing. Unlock accepts fingerprint, face or the phone's screen lock. Android needs `MainActivity : FlutterFragmentActivity`, `USE_BIOMETRIC` and an AppCompat `LaunchTheme` parent — do not revert those.

### Search & PDF Statement

Activity search goes through `matchesQuery()` (`lib/utils/transaction_search.dart`): title, category, notes, `#tags`, and amounts as typed (`1500` finds 1500, 1500.50, 21500). A typed search covers every month (or the chosen range), with a heading per month; an open but empty search keeps the month on screen. The result count and every empty state name the period through `periodPhrase` (`lib/utils/transaction_filters.dart`), after Fold 1597364899. Tests: `test/screens/activity_all_months_test.dart`. Profile → **Export PDF statement** builds a statement with `buildStatementPdf()` (`lib/utils/statement_pdf.dart`, `pdf` package, Geist embedded for currency symbols), saves it to the documents folder and opens it with `open_file`.

## Security Notes

- User data is protected by Android's app sandbox. The database file is not separately encrypted, so never claim it is. `firestore.rules` is deny-all, only to shut the old Firebase project; the app does not use it.
- Notifications with amounts use `NotificationVisibility.private`. Exported PDF statements and backup zips are removed from the temp folder at every cold start (`deleteStatements()`) and after an erase or restore.
- `android:allowBackup="false"` plus `dataExtractionRules` (`res/xml/data_extraction_rules.xml`, excludes everything from cloud backup and device transfer on Android 12+) and `usesCleartextTraffic="false"`.
- Release signing: Gradle `release` config, env-only credentials with no defaults (CI fails when `COSTLY_KEYSTORE` or a password secret is missing). Release builds set `isMinifyEnabled` / `isShrinkResources` with keeps in `android/app/proguard-rules.pro`. CI actions are pinned to commit SHAs, secrets are scoped per step, and the keystore is deleted in an `always()` step.
- No self-update: Play forbids apps installing APKs, so `REQUEST_INSTALL_PACKAGES` is gone and updates come from Play (sideload users install the release APK by hand).
- Reminders use `AndroidScheduleMode.inexactAllowWhileIdle`; `USE_EXACT_ALARM` is reserved by Play for alarm and calendar apps.
- Privacy policy and the data-deletion page live in `docs/` (GitHub Pages); Profile → About links the policy (`kPrivacyPolicyUrl`). `docs/play-store.md` is the launch checklist.

## CI Notes

- GitHub Actions workflow in `.github/workflows/github_release_on_tag.yml` — fires only on version tags. It runs `flutter analyze --no-fatal-infos` and `flutter test` right after `pub get`, so a red suite blocks the release; checkout uses `persist-credentials: false`
- Required GitHub secrets: `DEBUG_KEYSTORE_BASE64`. Also required (no defaults): `COSTLY_STORE_PASSWORD`, `COSTLY_KEY_ALIAS`, `COSTLY_KEY_PASSWORD`.
- The workflow only accepts tags shaped `vMAJOR[.MINOR[.PATCH]]`.
- The bundle step also fails if the Play AAB contains `assets/images/shops/` (shop logos are GitHub-only).
- Flavours: the release APK is `--flavor github` (`app-github-release.apk`, with the bank-SMS inbox); the AAB is `--flavor play` (`bundle/playRelease/app-play-release.aab`). The bundle step greps its manifest and fails if `READ_SMS` is present, so the release then ships without the `.aab`.
- Release notes come from `tool/release_notes.sh` (commit subjects since the previous tag: `feat` → New, `fix` → Fixes, `perf` → Faster, `refactor` → Improvements; docs/ci/chore/test/merge commits are left out), passed as `body_path`. GitHub's generated notes only list merged PRs, so write commit subjects as user-facing sentences. Preview: `bash tool/release_notes.sh vX.Y.Z SakithaSamarathunga33/Costly`.
- `versionCode` is set from Unix time (not `run_number`) to guarantee strictly increasing codes across re-tags
- Package id is `com.sakithasamarathunga.costly` (Play refuses `com.example.*`; fixed after the first upload). The Play AAB is built with every ABI; the release APK is arm64-only (`--target-platform android-arm64 --split-debug-info=build/symbols`): ~22 MB instead of the old 63.5 MB fat APK. 32-bit-only phones and x86 emulators need a debug build (`flutter run`). The keystore is passed via `COSTLY_KEYSTORE` and the workflow verifies the APK's signer before publishing.
- The launcher-icon source is `assets/source/newicon.png` (not bundled); the old 336px runtime copy `assets/images/newicon.png` was deleted. Regenerate launcher icons from the source file.
- `tool/preview_main.dart` is a dev-only web harness (widgets/setup/history/download dialog in light+dark with real fonts and fake data): `flutter build web --target tool/preview_main.dart`.

## All Features Implemented

All originally planned features are complete:

| # | Feature | Key files |
|---|---------|-----------|
| 1 | Budget Management | `lib/models/budget_model.dart`, `lib/services/budget_service.dart`, `lib/providers/budget_provider.dart`, `lib/screens/budget_settings.dart` |
| 2 | Recurring Transactions | `lib/models/recurring_transaction_model.dart`, `lib/services/recurring_transaction_service.dart`, `lib/providers/recurring_transaction_provider.dart`, `lib/screens/recurring_transactions_screen.dart` |
| 3 | Savings Goals | `lib/models/savings_goal_model.dart`, `lib/services/savings_goal_service.dart`, `lib/providers/savings_goal_provider.dart`, `lib/screens/savings_goals_screen.dart` |
| 4 | Debt Tracking | `lib/models/debt_model.dart`, `lib/services/debt_service.dart`, `lib/providers/debt_provider.dart`, `lib/screens/debts_screen.dart` |
| 5 | Income Analytics | `lib/screens/analytics.dart` (Income tab) |
| 6 | Date Range Filtering | `lib/providers/transaction_provider.dart` |
| 7 | Category Spending Trends | `lib/screens/analytics.dart` (Trends tab) |
| 8 | Notifications | `lib/services/notification_service.dart`, `lib/screens/notification_settings_screen.dart` |
| 9 | Dark Mode | `lib/providers/theme_provider.dart`, `lib/main.dart`, `lib/screens/profile.dart` |
| 10 | Transaction Tags | `lib/models/transaction_model.dart`, `lib/widgets/tag_input_field.dart`, `lib/screens/add_expense.dart`, `lib/screens/add_income.dart`, `lib/screens/transactions_history.dart` |
| 11 | Bulk Operations | `lib/screens/transactions_history.dart`, `lib/screens/income_list_screen.dart`, `lib/screens/expense_list_screen.dart` |
| 12 | Backup, Restore & Erase | `lib/services/backup_service.dart`, `lib/screens/data_actions.dart`, `lib/services/profile_service.dart` |
