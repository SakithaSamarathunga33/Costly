<div align="center">

<img src="docs/readme_images/costly-banner.png" alt="Costly: Your Money. A Better Tomorrow. Track, plan, save, grow." width="100%"/>

# Costly: a private, offline expense and budget tracker for Android

**Personal finance that stays out of your way — know where your money goes.**

[Website](https://costly.sakitha.com/) · [Download the APK](https://github.com/SakithaSamarathunga33/Costly/releases/latest) · [Privacy policy](https://costly.sakitha.com/privacy-policy) · [FAQ](#faq)

[![Latest release](https://img.shields.io/github/v/release/SakithaSamarathunga33/Costly?label=release&color=5D3891)](https://github.com/SakithaSamarathunga33/Costly/releases/latest)
[![Build](https://github.com/SakithaSamarathunga33/Costly/actions/workflows/github_release_on_tag.yml/badge.svg)](https://github.com/SakithaSamarathunga33/Costly/actions/workflows/github_release_on_tag.yml)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

*A cross-platform expense, budget and savings tracker built with **Flutter** that keeps everything on your phone: no accounts, no servers, no internet permission. A month-aware dashboard, searchable history, analytics, budgets, recurring payments, savings goals, debts and pay-later plans, multiple wallets with transfers, receipts and split bills, light/dark themes, an app lock and an Android home-screen widget.*

</div>

---

## Contents

- [Screenshots](#screenshots)
- [Features](#features)
- [Design system and accessibility](#design-system-and-accessibility)
- [Architecture](#architecture)
- [Project layout](#project-layout)
- [Getting started](#getting-started)
- [Configuration](#configuration)
- [Build, sign and release](#build-sign-and-release)
- [Testing and quality](#testing-and-quality)
- [Performance and app size](#performance-and-app-size)
- [Troubleshooting](#troubleshooting)
- [Roadmap](#roadmap)
- [FAQ](#faq)
- [Contributing](#contributing)
- [License](#license)

---

## Screenshots

Light theme on the left, dark theme on the right of each pair. These are renders of the real widgets and screens with sample data (produced by [`tool/preview_main.dart`](#visual-preview)).

<table>
  <tr>
    <td align="center" width="50%"><img src="docs/readme_images/preview-home.png" alt="Home dashboard in light and dark"/><br/><sub><b>Home</b>: balance hero, quick actions, budget, recent activity</sub></td>
    <td align="center" width="50%"><img src="docs/readme_images/preview-history.png" alt="History in light and dark"/><br/><sub><b>History</b>: filters, Income/Expenses/Net summary, one card per day</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/readme_images/preview-analytics.png" alt="Analytics in light and dark"/><br/><sub><b>Analytics</b>: six-month chart, category donut, grouped top categories</sub></td>
    <td align="center"><img src="docs/readme_images/preview-budget.png" alt="Budget settings in light and dark"/><br/><sub><b>Budget</b>: monthly limit, one card of category limits, pinned Save</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/readme_images/preview-debts.png" alt="Debts and loans in light and dark"/><br/><sub><b>Debts and loans</b>: net position, owed by me / owed to me</sub></td>
    <td align="center"><img src="docs/readme_images/preview-savings.png" alt="Savings goals in light and dark"/><br/><sub><b>Savings goals</b>: total progress ring and per-goal cards</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/readme_images/preview-profile.png" alt="Profile in light and dark"/><br/><sub><b>Profile</b>: grouped settings, appearance, currency, privacy</sub></td>
    <td></td>
  </tr>
</table>

---

## Features

### Dashboard
- Time-of-day greeting, notification shortcut and profile avatar (photo or initials).
- **Balance hero** for the selected month with a month switcher, income and expense tiles that open the full lists, and a "vs last month" comparison line.
- **Quick actions**: add income, add expense, budgets, recurring, and **More** (a sheet with Savings goals, Debts and Wallets).
- **First-run checklist** (add a transaction, set a budget, pick a currency) that hides itself once done or dismissed.
- **Monthly budget card** (shown when an overall budget is set) with used percentage, remaining amount and days left; colour shifts to gold at 80% and red when over budget.
- **Recent transactions** (latest five), skeleton loading state and an inviting empty state.
- Floating glass bottom navigation with four tabs (Home, Activity, Analytics, Profile). Tabs stay alive, so switching back keeps scroll position, filters and search. The add button on the Activity tab and Home's quick actions open the add sheet.

### Transactions
- **One shared add/edit sheet**: a big amount with a pinned keypad and Save button (hardware keyboard works on web and desktop), live summary chips (category, date, wallet), a category grid that lists your most-used categories first, a Today / Yesterday / Pick date choice and a **Details** popup beside *Manage* for the optional title, notes, tags, receipt and split. An empty title saves as the category name. Leaving with unsaved changes asks for confirmation.
- **Custom categories**: create, edit (renaming updates existing transactions) and delete (deleting removes only that type's transactions in the category). Nine default expense and five default income categories are built in.
- **Edit screen** can also switch a transaction between expense and income.
- **History**: search across title, category and notes; All / Income / Expenses filters; category and date-range filters; tap a `#tag` to filter by it; an Income / Expenses / Net summary for whatever is on screen; transactions grouped into one card per day with the daily net.
- **Swipe to delete** a row, or **long-press to multi-select** with Select all and a confirmed bulk delete.
- Dedicated **Income** and **Expense** lists with a month total, search and the same selection tools.

### Money management
- **Budgets**: one overall monthly limit plus per-category limits (each row shows what was spent), with progress bars that turn amber at 80% and red when exceeded. Save stays pinned to the bottom.
- **Recurring transactions**: daily, weekly or monthly templates that are turned into real transactions automatically when the app opens.
- **Savings goals**: targets, contributions and progress bars.
- **Debts and loans**: a net-position card (what you are owed minus what you owe), separate lists for money you owe and money owed to you, due dates with an overdue marker, and payments with progress.
- **Analytics** with three tabs: *Expenses* (six-month bars, category donut, top categories with budget bars), *Income* (six-month bars, income vs expenses, income by source) and *Trends* (per-category six-month charts). A custom date range filters the totals.
- **Wallets and transfers**: any number of wallets (a default **Main** wallet always exists), per-wallet balances with an opening balance, and transfers between wallets that never count as income or expense. Deleting a wallet moves its transactions and recurring templates to another one.
- **Pay-later plans** (Koko, Mintpay, Payzy): installment plans on the Debts screen. Money moves only when you mark an installment paid, which books an expense in the plan's category; a reminder arrives two days before each due date.
- **Bank SMS inbox** (GitHub APK only, off by default): finds transactions in BOC, HNB, Pan Asia and other bank alerts when you open the app, on the phone itself. Each one waits in a review list; one tap opens the add sheet already filled in. The Play Store build does not ask for SMS access. Wallets can be linked to a bank (logo, account digits), and an optional switch adds alerts from a linked bank straight into that wallet, with a notification and an `#sms` tag; **Ignore all** clears an old backlog.
- **Receipts and split bills**: attach a receipt photo (kept on the phone) and split one bill across several categories; the parts stay linked so budgets and analytics need nothing special.
- **Notifications**: a daily reminder at a time you choose, and **budget alerts**: adding an expense that takes the month's overall budget past 80% (warning) and again past 100% (exceeded) sends one notification each time the line is crossed. Both can be switched off in Notification settings.

### Your data and preferences
- **Local-only**: all records and photos stay on the phone. First-run setup explains this and asks only for a name and currency.
- **Backup and restore**: one zip file of everything, saved wherever you choose through the share sheet; restoring it is how data moves to a new phone.
- **Profile**: photo, display name, phone, currency (10 currencies).
- **Appearance**: Light, Dark or System, saved on the device.
- **App lock** (optional): fingerprint, face or the phone's screen lock after a grace period you choose; screenshots and the recents preview are blocked while it is on.
- **Search and export**: search across title, category, notes, `#tags` and amounts; export a **PDF statement** for a date range.
- **Erase all data**, confirmed by App lock or a typed word.
- **Home-screen widget** (Android, 3x1): this month's spend and your balance, hidden while the app is locked, plus a **+** that opens the Add expense sheet.
- **Privacy policy** opens from Profile → About.

### Cross-platform
Runs on Android, iOS, web and desktop from one codebase. Release APKs are built by CI for Android; the other targets run from source.

---

## Design system and accessibility

The interface is built from a small token-based design system in `lib/theme` and a shared widget library in `lib/widgets`, so screens stay consistent and can be restyled in one place.

| Piece | Where | Notes |
|---|---|---|
| Colour tokens | `lib/theme/app_colors.dart` | `AppColors` `ThemeExtension` (`context.colors`) with light and dark palettes: brand violet, gold accent, income green, expense red, surfaces, text, `border` (decorative) and `borderStrong` (component outlines, 3:1). |
| Typography | `lib/theme/app_typography.dart` | **Geist** (bundled in `assets/fonts/`) for headings and every money figure, with tabular figures; **Inter** for body text (also bundled, so there is no runtime font fetch). |
| Spacing, radii, shadows | `lib/theme/app_spacing.dart` | 4-pt spacing scale, radius scale, card/floating/glow shadows per brightness. |
| Theme | `lib/theme/app_theme.dart` | Builds Material 3 `ThemeData` and maps the full `ColorScheme` from the tokens so untouched Material widgets match. |
| Widgets | `lib/widgets/` | `feedback` (buttons, `Tappable`, dialogs, empty state, skeletons), `inputs`, `layout` (top bar, card, bottom sheet, section header, auth header), `money` (hero card, tile, money text), `transactions` (form, grouped list, summary strip), `progress`, `charts`. |

**Accessibility**
- Text and money colours meet **WCAG AA (4.5:1)** in both themes; component outlines meet 3:1. A unit test (`test/theme/contrast_test.dart`) fails if a token change breaks this.
- Touch targets are at least **48 dp**. One shared `Tappable` gives every control a semantic tap action, a visible focus ring, Enter/Space activation and a pointer cursor, so screen readers, switch access and keyboards all work.
- Text fields expose their label, hint and error to assistive tech; errors are inline with an icon and focus moves to the first invalid field. Toasts are live regions and errors stay on screen longer.
- Income and expense are never distinguished by colour alone: amounts carry a `+` / `−` sign.
- **Reduced motion** is respected (entrance animations, shimmer and the splash intro shorten or stop).
- System **font scaling** is honoured up to **200%**; overflow tests fail the build if a layout breaks at 2x.
- Placeholder and caption text use a dedicated token that passes 4.5:1; nothing renders below 12 sp. White text on the brand gradient is checked too.

### Visual preview
`tool/preview_main.dart` is a dev-only Flutter web harness that renders the shared widgets, the Home layout, History and Setup in light and dark with real fonts and sample data, so design changes can be reviewed (and screenshots regenerated) on the web. The real app does not run on the web.

```bash
flutter build web --target tool/preview_main.dart --release --output build/preview
# serve build/preview, then open  index.html?page=home|history|login|download|kit   (add &ts=1.3 to preview 130% text)
```

---

## Architecture

<p align="center">
  <img src="docs/readme_images/costly-architecture.png" alt="Costly system architecture (dark): clients, Flutter UI layer, Provider state, services and on-device storage, plus the GitHub Actions release pipeline" width="100%"/>
</p>

```
Screens (UI)  →  Providers (ChangeNotifier state)  →  Services (I/O)  →  on-device database and files
```

- **State**: [`provider`](https://pub.dev/packages/provider) with `ChangeNotifier`s registered at the app root in `lib/main.dart`.
- **Data**: one [sembast](https://pub.dev/packages/sembast) database on the phone, reached only through `lib/services`; providers call services, screens call providers. Widgets in `lib/widgets/transactions` are callback-driven and provider-free, which is what makes them easy to test.
- **Navigation**: `MainShell` keeps the four nav tabs alive in an `IndexedStack`. Other screens use named routes in `generateRoute()` with four transitions: a blurred sheet for add/edit, a fade into the shell, slide-up for other pushed screens and a fade for setup.
- **Start-up**: photos, notifications, theme and app lock initialise in parallel; the splash loads the profile, transactions and wallets while its intro plays. The splash owns that one full transactions read, and Home skips its own fetch when the data is already loaded.
- **Writes**: every service write goes through `committed()`. A failure is published on `WriteFailures`, shown as an error toast and rethrown, so a write that did not reach the disk is never treated as saved.
- **Error handling**: `FlutterError.onError`, `PlatformDispatcher.onError` and a release `ErrorWidget` are set in `main()`; providers expose an `error` and screens show a retry state.

**Providers**

| Provider | Responsibility |
|---|---|
| `ProfileProvider` | The one local profile, setup state, photo, erase |
| `TransactionProvider` | Income/expense/transfer CRUD, month selection, filters, rolling analytics. Derived getters are cached per `version` |
| `CategoryProvider` | User-defined categories |
| `BudgetProvider` | Overall and per-category monthly limits |
| `RecurringTransactionProvider` | Templates and auto-generation on app open |
| `SavingsGoalProvider` | Goals and contributions |
| `DebtProvider` | Debts, pay-later plans, payments and installment reminders |
| `WalletProvider` | Wallets, the default wallet and delete targets |
| `ThemeProvider` | Light / dark / system, persisted in `SharedPreferences` (`theme_mode`) |

**Database stores**

| Store | Contents |
|---|---|
| `profile` | Name, phone, currency, photo name |
| `transactions` | Income, expense and transfer documents: `tags`, `walletId` / `toWalletId`, `receiptUrl`, `splitId` |
| `wallets` | Name, icon, colour, opening balance, default flag |
| `custom_categories` | User-defined categories (name, icon, colour, type) |
| `budgets` | One document per user and month: `{userId}_{yyyy}_{mm}` |
| `recurring_transactions` | Repeating income/expense templates |
| `savings_goals` | Goals with contributions |
| `debts` | Debts, repayments and pay-later plans |

**Routes**

| Route | Screen |
|---|---|
| `/splash_screen` | Animated splash that decides where to go |
| `/setup` | First-run setup |
| `/home_dashboard` | Main shell, Home tab |
| `/add_expense`, `/add_income` | Add flows (shared form) |
| `/edit_transaction` | Edit a transaction (argument: `TransactionModel`) |
| `/transactions_history` | Main shell, Activity tab |
| `/income_list`, `/expense_list` | Month lists |
| `/analytics` | Main shell, Analytics tab (Expenses / Income / Trends) |
| `/profile` | Main shell, Profile tab |
| `/edit_profile` | Edit profile |
| `/budget_settings` | Budgets |
| `/recurring_transactions` | Recurring templates |
| `/savings_goals` | Savings goals |
| `/debts` | Debts, loans and pay-later plans |
| `/wallets`, `/transfer` | Wallets and the transfer sheet |
| `/notification_settings` | Reminders and alerts |

**Tech stack**

| Area | Choice |
|---|---|
| UI | Flutter (Material 3), Geist + Inter (both bundled), `material_symbols_icons` |
| State | `provider` |
| Data | `sembast` (on-device database) |
| Charts | Custom painters (donut, bars, sparkline, rings) |
| Media | `image_picker`, photos in the app's private folder |
| Notifications and widget | `flutter_local_notifications`, `timezone`, `home_widget` |
| Security | `local_auth` (app lock) |
| Documents | `pdf`, `open_file` (PDF statements); `archive`, `share_plus`, `file_picker` (backups) |
| Local storage | `shared_preferences`, `path_provider` |
| Utilities | `intl` |

---

## Project layout

```
lib/
├── main.dart                  # Providers, routes, transitions, start-up
├── models/                    # Transaction, wallet, budget, recurring, goal, debt, user
├── providers/                 # ChangeNotifier state (see table above)
├── services/                  # Database, photos, backup, notifications, app lock, home widget
├── screens/                   # One file per screen (+ shared income/expense list screen)
├── theme/                     # Colour, typography, spacing and theme tokens
├── utils/                     # Constants, toasts, search, PDF, alerts, image urls, friendly errors
└── widgets/                   # Shared widget library (feedback, inputs, layout, money, transactions, ...)
assets/
├── images/                    # Bundled images (pay-later provider logos)
├── fonts/                     # Geist and Inter (OFL)
└── source/                    # Original artwork (not bundled), used to generate launcher icons
android/ ios/ web/ windows/ linux/ macos/   # Platform runners
test/                          # Unit and widget tests
tool/preview_main.dart         # Dev-only visual preview harness
docs/                          # Design brief, superpowers specs/plans, README images
.github/workflows/             # Tag-triggered release build
CLAUDE.md                      # Guidance for AI coding assistants working in this repo
```

---

## Getting started

### Prerequisites

| Tool | Notes |
|---|---|
| Flutter (stable) and Dart `>=3.0 <4.0` | `flutter doctor` should be green for your target |
| Android Studio / Android SDK | For Android builds and emulators |
| **JDK 17** | Gradle 8.14 and the Android Gradle Plugin used here **do not work with JDK 25**. Install a JDK 17 and point Flutter at it: `flutter config --jdk-dir "<path to jdk-17>"` |
| Chrome | Only for the visual preview harness |

### Set up

```bash
git clone https://github.com/SakithaSamarathunga33/Costly.git
cd Costly
flutter pub get
```

No accounts or keys are needed: the app runs as soon as packages are installed.

### Run

```bash
flutter run --flavor github        # connected device or emulator (play = no SMS inbox)
flutter run -d windows             # desktop
```

`flutter run --flavor github` on an Android **emulator** builds every ABI, so x86 emulators work even though the release APK is arm64-only.

---

## Configuration

The app needs no keys or build settings. The only secrets are for signing releases, set as GitHub repository secrets:

| Setting | Purpose |
|---|---|
| `DEBUG_KEYSTORE_BASE64`, `COSTLY_STORE_PASSWORD`, `COSTLY_KEY_ALIAS`, `COSTLY_KEY_PASSWORD` | The permanent signing keystore and its credentials. All four are required; there are no defaults. |

---

## Build, sign and release

### Local build

```bash
flutter build apk --release --flavor github --target-platform android-arm64 --split-debug-info=build/symbols
flutter build appbundle --release --flavor play --split-debug-info=build/symbols
# output: build/app/outputs/flutter-apk/app-release.apk
```

Keep `build/symbols` if you want to de-obfuscate stack traces later.

### Signing

Updates depend on **every release being signed with the same key**:

- Android only installs a newer build over an existing app when the signing key matches, and Play accepts bundles only from the registered upload key.

The project therefore signs release builds with one permanent keystore.

```bash
# create it once, with your own strong passwords and alias
keytool -genkeypair -v -keystore costly-release.jks -alias costly -keyalg RSA -keysize 2048 -validity 10000

# one-line base64 for the GitHub secret DEBUG_KEYSTORE_BASE64
base64 -w0 costly-release.jks
```

Back the keystore and its passwords up somewhere private (a password manager, not the repo); if you lose it, existing installs can no longer be updated in place. With Play App Signing enabled, this key is only the *upload* key and Play can reset it.

`android/app/build.gradle.kts` defines a `release` signing config from `COSTLY_KEYSTORE`, `COSTLY_STORE_PASSWORD`, `COSTLY_KEY_ALIAS` and `COSTLY_KEY_PASSWORD` (all required, no defaults; a CI build without `COSTLY_KEYSTORE` fails). A local release build with no `COSTLY_KEYSTORE` falls back to the debug key, which is fine for testing and must never be published. Release builds are minified and resource-shrunk (`proguard-rules.pro`).

### Releasing with GitHub Actions

`.github/workflows/github_release_on_tag.yml` builds and publishes an APK whenever a version tag is pushed (or when run manually with an existing tag).

```bash
git tag v3.7.0
git push origin v3.7.0
```

What the workflow does:

1. Normalises the tag (`v3.7` becomes `3.7.0`) and rewrites `pubspec.yaml` to `version: <semver>+<unix time>` so the Android `versionCode` always increases.
2. Restores the signing keystore from `DEBUG_KEYSTORE_BASE64` (the build **fails** if the keystore, its password or its alias secret is missing rather than shipping a random key).
3. Builds a release APK for **arm64** with `--split-debug-info`.
4. **Verifies** the APK's signing certificate matches the keystore and refuses to publish on a mismatch.
5. Builds a signed **Play bundle** (`.aab`, every ABI) as a non-blocking step: if it fails, the APK release still ships.
6. Publishes a GitHub Release with the APK (and the AAB when built) attached and generated release notes.

Third-party actions are pinned to commit SHAs, each secret is exposed only to the step that needs it, and the keystore file is deleted at the end of the job.

| Secret | Required | Purpose |
|---|---|---|
| `DEBUG_KEYSTORE_BASE64` | Yes | Permanent signing keystore (base64) |
| `COSTLY_STORE_PASSWORD`, `COSTLY_KEY_ALIAS`, `COSTLY_KEY_PASSWORD` | Yes | Keystore credentials. No defaults: the workflow and Gradle fail when one is missing |

If pushing a tag does not start a run, enable Actions under *Settings → Actions → General*.

### Installing a release

Download `Costly-<version>.apk` from the [Releases](https://github.com/SakithaSamarathunga33/Costly/releases) page and open it on an arm64 Android phone (allow "Install unknown apps" for your browser or file manager). If Android reports a package conflict, the installed copy was signed with a different key: uninstall it once, then install the new APK. Later releases install over it; there is no in-app updater, so check the Releases page (Play handles updates for store installs).

---

## Testing and quality

```bash
flutter analyze
flutter test
```

- **Widget tests** for every shared widget (buttons, inputs, dialogs, tiles, hero card, grouped list, summary strip, and more).
- **Behaviour tests** for the transaction form (validation, unsaved-changes guard, submit contract, category handling), route resolution, wallets and pay-later plans.
- **Design-token tests**: WCAG contrast for text, money, placeholder and gradient colours in both themes, and colour/spacing tokens.
- **Accessibility tests**: semantic tap actions on every shared control, field labels and live-region toasts, and overflow checks at 2x text scale for the key widgets and every screen.
- **Logic tests** for the provider cache, recurring booking ids, installment reminders and booking, write-failure reporting, image URL transforms and category ordering.
- An **app smoke test** boots the app and walks the splash.

Tests use `testWidgets` and avoid leaving pending timers so they stay deterministic.

---

## Performance and app size

The release APK dropped from **63.5 MB to about 21.6 MB (−66%)**:

| Change | Effect |
|---|---|
| Ship **arm64 only** (`--target-platform android-arm64`) | Removes the armeabi-v7a and x86_64 copies of the Flutter engine and app code (~40 MB) |
| `--split-debug-info` | Strips Dart symbol tables from `libapp.so` |
| Removed two unused images and downscaled the runtime icon | −3.3 MB and −1.4 MB |

What remains is mostly Flutter's engine (~11 MB) and the compiled app (~6 MB).

Runtime and start-up improvements: independent start-up tasks run in parallel; the splash loads data during its intro instead of after it, and a cold start reads the transactions collection once; `TransactionProvider` caches its month filter and totals per `version`, so rebuilds stop rescanning every row; screens use `context.select` for narrow reads; lists build lazily; avatars and receipts are resized (Cloudinary transform plus `ResizeImage`); Inter is bundled instead of fetched; release builds are minified and resource-shrunk.

> The release APK contains native code for arm64 only. A 32-bit-only phone or an x86 emulator may still install it (a few small helper libraries ship for every ABI) but it will not start. Use `flutter run --flavor github` (which builds every ABI) for those targets, or build without `--target-platform`.

---

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| "App not installed as package conflicts" when updating | The installed app was signed with a different key. Uninstall once, then install the new APK. |
| Release CI fails at "Restore debug keystore" or "Signing secrets have no defaults" | One of `DEBUG_KEYSTORE_BASE64`, `COSTLY_STORE_PASSWORD`, `COSTLY_KEY_ALIAS`, `COSTLY_KEY_PASSWORD` is missing. Add it and re-run the failed job. |
| Release CI fails at "Verify APK signing key" | The built APK was not signed with the secret keystore. Check that `COSTLY_KEYSTORE` reaches Gradle (see `android/app/build.gradle.kts`). |
| "Java 25 is incompatible with Gradle 8.14" | Use JDK 17: `flutter config --jdk-dir "<jdk-17 path>"`. |
| A save shows an error toast | The phone could not write to the app's storage, most often because it is full. Free some space and try again. |
| Release build crashes in a plugin that works in debug | R8 removed a class. Add a keep rule to `android/app/proguard-rules.pro`. |

---

## Roadmap

Ideas, not commitments:

- Export to CSV (PDF statements already exist)
- Multi-currency conversion and per-account currencies
- Recurring transfers and per-wallet currencies
- A navigation rail and wider layouts for tablets and desktop
- Full localisation (l10n) and locale-aware date and currency formats
- Crash reporting (the hook is in `reportError()`)
- iOS release pipeline
- Per-category budget alerts (today only the overall monthly budget notifies)

---

## FAQ

### What is Costly?

A free, open-source expense and budget tracker for Android. It records income and expenses, sets monthly budgets, tracks savings goals, debts and pay-later plans, books recurring payments and handles several wallets, all on your phone.

### Does Costly need an account or the internet?

No. There are no accounts and no servers, and the app doesn't have Android's internet permission. Everything you enter, including receipt photos, stays on your phone.

### How do I install it?

Download `Costly-<version>.apk` from the [latest release](https://github.com/SakithaSamarathunga33/Costly/releases/latest) and open it on an arm64 Android phone. See [Installing a release](#installing-a-release).

### How do I move my data to a new phone?

Profile → **Your data** → **Back up** saves everything to one zip file wherever you choose. On the new phone, pick **Restore from a backup** during setup.

### Can I set budgets and get alerts?

Yes. Set an overall monthly limit and per-category limits. Costly warns you at 80% of the monthly budget and again when it's exceeded, and can send a daily reminder to log your spending.

### Is Costly free?

Yes. It's open source under the MIT license, with no ads.

---

## Contributing

1. Fork the repository.
2. Create a branch: `git checkout -b feature/your-idea`.
3. Keep `flutter analyze` and `flutter test` green, and add tests for new behaviour.
4. Use design tokens (`context.colors`, `AppTypography`, `AppSpacing`) rather than hard-coded colours and font sizes; keep touch targets at 48 dp.
5. Commit with clear messages and open a Pull Request.

---

## License

MIT. See [LICENSE](LICENSE).

---

<div align="center">

**Built with Flutter**

If this project helps you, consider giving it a star.

</div>
