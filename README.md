<div align="center">

<img src="assets/images/newicon.png" alt="Costly" width="120"/>

# Costly

**Personal finance that stays out of your way — know where your money goes.**

[![Latest release](https://img.shields.io/github/v/release/SakithaSamarathunga33/Costly?label=release&color=5D3891)](https://github.com/SakithaSamarathunga33/Costly/releases/latest)
[![Build](https://github.com/SakithaSamarathunga33/Costly/actions/workflows/github_release_on_tag.yml/badge.svg)](https://github.com/SakithaSamarathunga33/Costly/actions/workflows/github_release_on_tag.yml)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Firebase](https://img.shields.io/badge/Firebase-Auth%20%2B%20Firestore-FFCA28?logo=firebase&logoColor=black)](https://firebase.google.com)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

*A cross-platform expense, budget and savings tracker built with **Flutter** and **Firebase**: a month-aware dashboard, searchable history, analytics, budgets, recurring payments, savings goals, debt tracking, light/dark themes and in-app updates.*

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
- [In-app updates](#in-app-updates)
- [Optional backend server](#optional-backend-server)
- [Testing and quality](#testing-and-quality)
- [Performance and app size](#performance-and-app-size)
- [Troubleshooting](#troubleshooting)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)

---

## Screenshots

Light theme on the left, dark theme on the right of each pair. These are renders of the real widgets and screens with sample data (produced by [`tool/preview_main.dart`](#visual-preview-without-a-login), so no account is needed to regenerate them).

<table>
  <tr>
    <td align="center" width="50%"><img src="docs/readme_images/preview-home.png" alt="Home dashboard in light and dark"/><br/><sub><b>Home</b>: balance hero, quick actions, budget, recent activity</sub></td>
    <td align="center" width="50%"><img src="docs/readme_images/preview-history.png" alt="History in light and dark"/><br/><sub><b>History</b>: filters, Income/Expenses/Net summary, one card per day</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/readme_images/preview-login.png" alt="Login in light and dark"/><br/><sub><b>Sign in</b>: email/password and Google</sub></td>
    <td align="center"><img src="docs/readme_images/preview-update.png" alt="In-app update download progress"/><br/><sub><b>In-app update</b>: live download progress with size, speed and time left</sub></td>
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
    <td align="center"><img src="docs/readme_images/preview-profile.png" alt="Profile in light and dark"/><br/><sub><b>Profile</b>: grouped settings, appearance, currency, updates</sub></td>
    <td></td>
  </tr>
</table>

---

## Features

### Dashboard
- Time-of-day greeting, notification shortcut and profile avatar (photo or initials).
- **Balance hero** for the selected month with a month switcher, income and expense tiles that open the full lists, and a "vs last month" comparison line.
- **Quick actions**: add expense, add income, budgets, savings goals.
- **Monthly budget card** (shown when an overall budget is set) with used percentage, remaining amount and days left; colour shifts to amber at 80% and red when over budget.
- **Recent transactions** (latest five), skeleton loading state and an inviting empty state.
- Floating bottom navigation (Home, History, quick-add, Stats, You). The centre button opens a sheet to add an expense or income.

### Transactions
- **One shared form** for adding and editing: large amount input, title, category chips, date field with Today/Yesterday shortcuts, tags and notes. Leaving with unsaved changes asks for confirmation.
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
- **Notifications**: a daily reminder at a time you choose, and **budget alerts**: adding an expense that takes the month's overall budget past 80% (warning) and again past 100% (exceeded) sends one notification each time the line is crossed. Both can be switched off in Notification settings.

### Account and preferences
- **Email/password and Google sign-in**, Remember me, password reset by email.
- **Profile**: photo upload (Cloudinary), display name, phone, currency (10 currencies), change password, delete account (re-authenticates first and also removes the user document).
- **Appearance**: Light, Dark or System, saved on the device.
- **Check for updates** compares the installed version with the newest GitHub release and installs it in place (see [In-app updates](#in-app-updates)).

### Cross-platform
Runs on Android, iOS, web and desktop from one codebase. Release APKs are built by CI for Android; the other targets run from source.

---

## Design system and accessibility

The interface is built from a small token-based design system in `lib/theme` and a shared widget library in `lib/widgets`, so screens stay consistent and can be restyled in one place.

| Piece | Where | Notes |
|---|---|---|
| Colour tokens | `lib/theme/app_colors.dart` | `AppColors` `ThemeExtension` (`context.colors`) with light and dark palettes: brand violet, orange accent, income green, expense red, surfaces, text, `border` (decorative) and `borderStrong` (component outlines, 3:1). |
| Typography | `lib/theme/app_typography.dart` | **Sora** for display, headings and hero amounts; **Inter** for body, labels and list amounts (tabular figures). Loaded through `google_fonts`. |
| Spacing, radii, shadows | `lib/theme/app_spacing.dart` | 4-pt spacing scale, radius scale, card/floating/glow shadows per brightness. |
| Theme | `lib/theme/app_theme.dart` | Builds Material 3 `ThemeData` and maps the full `ColorScheme` from the tokens so untouched Material widgets match. |
| Widgets | `lib/widgets/` | `feedback` (buttons, dialogs, empty state, skeletons, download progress), `inputs`, `layout` (top bar, card, bottom sheet, section header, auth header), `money` (hero card, tile, money text), `transactions` (form, grouped list, summary strip), `progress`, `charts`. |

**Accessibility**
- Text and money colours meet **WCAG AA (4.5:1)** in both themes; component outlines meet 3:1. A unit test (`test/theme/contrast_test.dart`) fails if a token change breaks this.
- Touch targets are at least **48 dp**; buttons, chips, rows, the hero card and the navigation FAB expose semantic labels for screen readers.
- Income and expense are never distinguished by colour alone: amounts carry a `+` / `−` sign.
- **Reduced motion** is respected (entrance animations, shimmer and the splash intro shorten or stop).
- System **font scaling** is honoured up to 130%, so large-text users get bigger text without broken layouts.
- Hint and caption text no longer use the disabled grey; nothing renders below 12 sp.

### Visual preview without a login
`tool/preview_main.dart` is a dev-only Flutter web harness that renders the shared widgets, the Home layout, History, Login and the update dialog in light and dark with real fonts and sample data, so design changes can be reviewed (and screenshots regenerated) without Firebase.

```bash
flutter build web --target tool/preview_main.dart --release --output build/preview
# serve build/preview, then open  index.html?page=home|history|login|download|kit   (add &ts=1.3 to preview 130% text)
```

---

## Architecture

```
Screens (UI)  →  Providers (ChangeNotifier state)  →  Services (I/O)  →  Firebase / HTTP
```

- **State**: [`provider`](https://pub.dev/packages/provider) with `ChangeNotifier`s registered at the app root in `lib/main.dart`.
- **Data**: all Firestore access lives in `lib/services`; providers call services, screens call providers. Widgets in `lib/widgets/transactions` are callback-driven and provider-free, which is what makes them testable without Firebase.
- **Navigation**: named routes in `generateRoute()` with two transitions (slide-up for most screens, fade for auth).
- **Start-up**: Firebase, notifications and theme initialise in parallel; the splash loads the account and transactions while its intro plays.

**Providers**

| Provider | Responsibility |
|---|---|
| `AuthProvider` | Session, sign-in/out, profile, password change, account deletion |
| `TransactionProvider` | Income/expense CRUD, month selection, filters, rolling analytics |
| `CategoryProvider` | User-defined categories |
| `BudgetProvider` | Overall and per-category monthly limits |
| `RecurringTransactionProvider` | Templates and auto-generation on app open |
| `SavingsGoalProvider` | Goals and contributions |
| `DebtProvider` | Debts and payments |
| `ThemeProvider` | Light / dark / system, persisted in `SharedPreferences` (`theme_mode`) |

**Firestore collections**

| Collection | Contents |
|---|---|
| `users` | Profile, currency, photo URL |
| `transactions` | Income and expense documents, including a `tags` array |
| `custom_categories` | User-defined categories (name, icon, colour, type) |
| `budgets` | One document per user and month: `{userId}_{yyyy}_{mm}` |
| `recurring_transactions` | Repeating income/expense templates |
| `savings_goals` | Goals with contributions |
| `debts` | Debts and repayments |

**Routes**

| Route | Screen |
|---|---|
| `/splash_screen` | Animated splash that decides where to go |
| `/login_screen`, `/register_screen` | Authentication |
| `/home_dashboard` | Dashboard |
| `/add_expense`, `/add_income` | Add flows (shared form) |
| `/edit_transaction` | Edit a transaction (argument: `TransactionModel`) |
| `/transactions_history` | History (optional category or `{type}` argument) |
| `/income_list`, `/expense_list` | Month lists |
| `/analytics` | Analytics (Expenses / Income / Trends) |
| `/profile`, `/edit_profile` | Profile and editing |
| `/budget_settings` | Budgets |
| `/recurring_transactions` | Recurring templates |
| `/savings_goals` | Savings goals |
| `/debts` | Debts and loans |
| `/notification_settings` | Reminders and alerts |

**Tech stack**

| Area | Choice |
|---|---|
| UI | Flutter (Material 3), Sora + Inter via `google_fonts` |
| State | `provider` |
| Auth and data | `firebase_auth`, `cloud_firestore`, `google_sign_in` |
| Charts | `fl_chart` |
| Media | `image_picker`, Cloudinary (profile photos) |
| Notifications | `flutter_local_notifications`, `timezone` |
| Local storage | `shared_preferences`, `path_provider` |
| Updates | `http`, `package_info_plus`, `pub_semver`, `open_file`, `permission_handler`, `url_launcher` |
| Utilities | `intl`, `crypto`, `http_parser` |

---

## Project layout

```
lib/
├── main.dart                  # Providers, routes, transitions, start-up
├── firebase_options.dart      # Generated by FlutterFire CLI
├── models/                    # Transaction, budget, recurring, goal, debt, user
├── providers/                 # ChangeNotifier state (see table above)
├── services/                  # Firestore/Auth/Cloudinary/notifications/backend + update service and APK downloader
├── screens/                   # One file per screen (+ shared income/expense list screen)
├── theme/                     # Colour, typography, spacing and theme tokens
├── utils/                     # Constants, toasts, day grouping, byte formatting
└── widgets/                   # Shared widget library (feedback, inputs, layout, money, transactions, ...)
assets/
├── images/                    # Bundled images (runtime icon, Google logo)
└── source/                    # Original artwork (not bundled), used to generate launcher icons
android/ ios/ web/ windows/ linux/ macos/   # Platform runners
server/                        # Optional Dart (Shelf + MongoDB) backend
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
| A Firebase project | Auth (Email/Password + Google) and Cloud Firestore |
| Chrome | Only for the visual preview harness |

### Set up

```bash
git clone https://github.com/SakithaSamarathunga33/Costly.git
cd Costly
flutter pub get
```

1. **Firebase**: create a project, enable *Email/Password* and *Google* sign-in, create a Firestore database, and register an Android app with package name `com.example.expense_tracker`.
2. Download `google-services.json` into `android/app/`, and run `flutterfire configure` to generate `lib/firebase_options.dart` (it must exist).
3. **Google Sign-In** needs the SHA-1 (and SHA-256) fingerprint of the key that signs your build registered on the Android app in the Firebase console, then a fresh `google-services.json`. See [Signing](#signing-and-google-sign-in).
4. Optional: [Cloudinary](#configuration) for profile photos.

### Run

```bash
flutter run                        # connected device or emulator
flutter run -d chrome              # web
flutter run -d windows             # desktop
```

With optional build-time settings:

```bash
flutter run \
  --dart-define=CLOUDINARY_CLOUD_NAME=xxx \
  --dart-define=CLOUDINARY_UPLOAD_PRESET=xxx \
  --dart-define=BACKEND_URL=https://your-backend.example.com
```

`flutter run` on an Android **emulator** builds every ABI, so x86 emulators work even though the release APK is arm64-only.

---

## Configuration

Nothing secret is stored in the repository. Values are injected at build time with `--dart-define` (locally) or GitHub Actions secrets (CI).

| Setting | Purpose | Where |
|---|---|---|
| `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_UPLOAD_PRESET` | Profile photo uploads (unsigned preset). Without them the app builds but uploads fail. See `cloudinary.defines.example`. | `--dart-define` / repo secrets |
| `BACKEND_URL` | Base URL of the optional backend. Defaults to `http://10.0.2.2:8080` (the Android emulator's localhost). | `--dart-define` |
| `kGitHubRepoOwner`, `kGitHubRepoName` | Which GitHub repo "Check for updates" reads releases from. | `lib/utils/constants.dart` |
| `DEBUG_KEYSTORE_BASE64` | The permanent signing keystore for release builds. | GitHub repo secret |

> **Note on Cloudinary:** anything passed with `--dart-define` is compiled into the APK and can be extracted, so the app never gets the API secret. It uploads with an *unsigned preset*; restrict the preset in the Cloudinary console (formats, max size, folder). Old profile photos are therefore not deleted from Cloudinary by the app.

### Firestore security rules

All user data is protected only by `firestore.rules` (each document is readable and writable only by its owner). Deploy them after every change and whenever you add a collection:

```bash
firebase deploy --only firestore:rules
```

Also restrict the Firebase API keys in Google Cloud Console (Android package + SHA-1, web referrers). App Check with Play Integrity is not usable here because releases are sideloaded from GitHub, not installed from Google Play.

---

## Build, sign and release

### Local build

```bash
flutter build apk --release --target-platform android-arm64 --split-debug-info=build/symbols
# output: build/app/outputs/flutter-apk/app-release.apk
```

Add the `--dart-define` flags above for Cloudinary/backend values. Keep `build/symbols` if you want to de-obfuscate stack traces later.

### Signing and Google Sign-In

Google Sign-In and in-app updates both depend on **every release being signed with the same key**:

- Google only accepts sign-in from apps whose signing certificate SHA-1 is registered in the Firebase console.
- Android only installs an update over an existing app when the signing key matches.

The project therefore signs release builds with one permanent keystore.

```bash
# create it once (default debug alias/passwords keep Gradle's debug signing config working)
keytool -genkeypair -v -keystore debug.keystore -alias androiddebugkey -storepass android -keypass android \
  -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US"

# fingerprints to register in Firebase (Project settings → your Android app → Add fingerprint)
keytool -list -v -keystore debug.keystore -alias androiddebugkey -storepass android | grep -E "SHA1|SHA256"

# one-line base64 for the GitHub secret DEBUG_KEYSTORE_BASE64
base64 -w0 debug.keystore
```

After adding the fingerprints, download the new `google-services.json` and commit it. Copy the keystore to `~/.android/debug.keystore` so local builds use the same key. Back the keystore up somewhere private; if you lose it, existing installs can no longer be updated in place.

`android/app/build.gradle.kts` reads the keystore path from the `COSTLY_KEYSTORE` environment variable when it is set (CI does this) and otherwise uses the default debug keystore.

### Releasing with GitHub Actions

`.github/workflows/github_release_on_tag.yml` builds and publishes an APK whenever a version tag is pushed (or when run manually with an existing tag).

```bash
git tag v2.14.0
git push origin v2.14.0
```

What the workflow does:

1. Normalises the tag (`v2.14` becomes `2.14.0`) and rewrites `pubspec.yaml` to `version: <semver>+<unix time>` so the Android `versionCode` always increases.
2. Restores the signing keystore from `DEBUG_KEYSTORE_BASE64` (the build **fails** if the secret is missing rather than shipping a random key).
3. Builds a release APK for **arm64** with `--split-debug-info`.
4. **Verifies** the APK's signing certificate matches the keystore and refuses to publish on a mismatch.
5. Publishes a GitHub Release with `Costly-<version>.apk` attached and generated release notes.

| Secret | Required | Purpose |
|---|---|---|
| `DEBUG_KEYSTORE_BASE64` | Yes | Permanent signing keystore (base64) |
| `COSTLY_STORE_PASSWORD`, `COSTLY_KEY_ALIAS`, `COSTLY_KEY_PASSWORD` | Optional | Keystore credentials. Default to the stock debug keystore (`android` / `androiddebugkey`); set them when you move to a real release key |
| `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_UPLOAD_PRESET` | Optional | Profile photo uploads in the built APK |

If pushing a tag does not start a run, enable Actions under *Settings → Actions → General*.

### Installing a release

Download `Costly-<version>.apk` from the [Releases](https://github.com/SakithaSamarathunga33/Costly/releases) page and open it on an arm64 Android phone (allow "Install unknown apps" for your browser or file manager). If Android reports a package conflict, the installed copy was signed with a different key: uninstall it once, then install the new APK. Later releases update in place.

---

## In-app updates

**Profile → Check for updates** reads the repository's GitHub releases and picks the highest published version that ships an `.apk` (drafts and pre-releases are skipped; two-part tags such as `v2.7` are understood as `2.7.0`).

If it is newer than the installed version, the prompt shows the version, **download size** and release notes. After confirming:

- The APK is **streamed to disk** (never buffered whole in memory) behind a live progress dialog showing a determinate bar, "`7.6 MB of 21.6 MB`", the percentage, download speed and time left, with a **Cancel** button that aborts immediately and deletes the partial file.
- If the server sends no `Content-Length`, the GitHub asset size is used for the total; if neither is known the bar is indeterminate.
- The app then asks for Android's "install unknown apps" permission if needed and opens the system installer.

On iOS and web the releases page opens in the browser instead. The logic lives in `lib/services/app_update_service.dart` and `lib/services/apk_downloader.dart`; the dialog is `lib/widgets/feedback/download_progress_dialog.dart`.

---

## Optional backend server

`server/` contains a standalone Dart server (Shelf, `shelf_router`, MongoDB via `mongo_dart`) that the app talks to through `BackendService`. **It is optional**: the app works without it, and every backend call is best-effort with a short timeout and fails silently.

Every endpoint except `/health` needs `Authorization: Bearer <Firebase ID token>`. The server verifies the token against Google's signing keys and only lets a caller touch their own data (`userId` must equal the token's uid; a mismatch is `403`).

| Endpoint | Purpose |
|---|---|
| `GET /health` | Liveness check (no auth) |
| `POST /transactions` | Store a transaction for the caller (mirrored from Firestore by `BackendService.syncTransaction`) |
| `GET /transactions/:userId` | List the caller's transactions |
| `DELETE /transactions/:transactionId` | Delete one of the caller's transactions |
| `GET /analytics/summary?userId=&month=YYYY-MM` | Monthly totals by category |

```bash
cd server
dart pub get
dart run bin/server.dart          # listens on $PORT (default 8080)
docker build -t costly-server .   # or build the container image
```

Point the app at it with `--dart-define=BACKEND_URL=https://...`. Outside debug builds the app only calls an `https://` backend, so the ID token never travels in cleartext.

| Environment variable | Purpose |
|---|---|
| `MONGO_URL` | MongoDB connection string. **Required**; the server exits without it. Never commit it. |
| `FIREBASE_PROJECT_ID` | Firebase project whose ID tokens are accepted (default `costly-fe754`) |
| `PORT` | Listen port (default `8080`) |

Check the auth gate without MongoDB: `cd server && dart run test/auth_check.dart`.

---

## Testing and quality

```bash
flutter analyze
flutter test
```

- **Widget tests** for every shared widget (buttons, inputs, dialogs, tiles, hero card, grouped list, summary strip, download dialog, and more).
- **Behaviour tests** for the transaction form (validation, unsaved-changes guard, submit contract, category handling), route resolution, the update-version parsing and the streaming downloader (progress, missing size, HTTP errors, cancellation).
- **Design-token tests**: WCAG contrast for text, money and outline colours in both themes, and colour/spacing tokens.
- An **app smoke test** boots the app with mocked Firebase core and walks the splash.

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

Runtime and start-up improvements: independent start-up tasks run in parallel; the splash loads data during its intro instead of after it; the intro is 1.8 s (0.3 s with reduced motion); page transitions are 320 ms; lists build lazily; the hero card avoids `BackdropFilter` blur; rows no longer re-animate on every scroll.

> The release APK contains native code for arm64 only. A 32-bit-only phone or an x86 emulator may still install it (a few small helper libraries ship for every ABI) but it will not start. Use `flutter run` (which builds every ABI) for those targets, or build without `--target-platform`.

---

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| Google Sign-In fails with "add the SHA-1 fingerprint..." | The APK's signing key is not registered in Firebase. Register its SHA-1/SHA-256 on the Android app, download a fresh `google-services.json`, rebuild. Check the signer with `apksigner verify --print-certs app.apk`. |
| "App not installed as package conflicts" when updating | The installed app was signed with a different key. Uninstall once, then install the new APK. |
| Release CI fails at "Restore debug keystore" | The `DEBUG_KEYSTORE_BASE64` secret is missing. Add it and re-run. |
| Release CI fails at "Verify APK signing key" | The built APK was not signed with the secret keystore. Check that `COSTLY_KEYSTORE` reaches Gradle (see `android/app/build.gradle.kts`). |
| "Java 25 is incompatible with Gradle 8.14" | Use JDK 17: `flutter config --jdk-dir "<jdk-17 path>"`. |
| Profile photo upload does nothing | Cloudinary keys were not passed as `--dart-define` values (or CI secrets). |
| Backend features silent | Expected when `BACKEND_URL` is unreachable; calls are best-effort. |
| Update check says "No GitHub release with an APK" | Push a version tag so CI publishes a release, and check `kGitHubRepoOwner` / `kGitHubRepoName`. |

---

## Roadmap

Ideas, not commitments:

- Export to CSV / PDF
- Multi-currency conversion and per-account currencies
- Biometric app lock
- Undo for deleted transactions
- Home-screen widgets
- iOS release pipeline
- Per-category budget alerts (today only the overall monthly budget notifies)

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
