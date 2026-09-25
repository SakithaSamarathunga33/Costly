# Play Store launch checklist

What the code already does and what only you can do in the consoles. Work top to bottom; the Firebase step must come before the first CI build with the new package id.

## Done in the repo

- Package id is `com.sakithasamarathunga.costly` (`android/app/build.gradle.kts`, Kotlin sources moved to `com/sakithasamarathunga/costly/`).
- In-app APK updater removed, along with `REQUEST_INSTALL_PACKAGES`.
- Reminders use inexact alarms; `USE_EXACT_ALARM` removed.
- `targetSdk` follows Flutter's default (36 on Flutter 3.47), which meets the Play minimum.
- Privacy policy and deletion page in `docs/`, linked from Profile → About.
- CI builds `Costly-x.y.z.aab` next to the APK on every tag.

## 1. Firebase: register the new package

The old Android app in Firebase is `com.example.expense_tracker`. Google Sign-In will fail until the new id has its own OAuth client.

1. Firebase console → Project settings → Your apps → **Add app → Android**.
2. Package name `com.sakithasamarathunga.costly`, nickname "Costly (Play)".
3. Add the SHA-1 of the CI keystore (the same key you use today) and, after step 3 below, the Play App Signing SHA-1.
4. Download the new `google-services.json` and replace `android/app/google-services.json`. Commit it.
5. Optionally run `flutterfire configure` so `lib/firebase_options.dart` and `firebase.json` point at the new app id.

The repo's current `google-services.json` only has the package name edited so the build passes; email sign-in works with it, Google Sign-In does not.

## 2. GitHub Pages

Repository → Settings → Pages → Source: **Deploy from a branch**, branch `main`, folder `/docs`. After a minute these resolve:

- https://sakithasamarathunga33.github.io/Costly/privacy-policy
- https://sakithasamarathunga33.github.io/Costly/delete-account

## 3. Play Console

1. Create the app. Category **Finance**, free, no ads.
2. **App integrity → App signing**: accept Play App Signing. Upload key = the CI keystore. Copy the **App signing key certificate SHA-1** and add it to the Firebase Android app (step 1.3). Without this every Play install fails Google Sign-In with `DEVELOPER_ERROR`.
3. **Store listing**: name "Costly", short and full description, 512 px icon, 1024×500 feature graphic, at least 4 phone screenshots (dark mode).
4. **Privacy policy** URL from step 2.
5. **Data safety** form. Answers that match the code:
   - Collects: **Email address**, **Name**, **User IDs** (account); **Photos** (optional profile/receipts); **Other financial info** (transactions the user enters).
   - Purpose for all: **App functionality**, **Account management**.
   - Shared with third parties: **No**.
   - Encrypted in transit: **Yes**. Users can request deletion: **Yes**, URL from step 2.
   - Collects location, contacts, messages, device IDs, crash logs, analytics: **No**.
6. **Account deletion** section: in-app path "Profile → Delete account", URL from step 2.
7. **Permissions declaration**: none of the sensitive ones remain. `POST_NOTIFICATIONS`, `USE_BIOMETRIC`, `RECEIVE_BOOT_COMPLETED` need no declaration.
8. **Content rating** questionnaire: finance app, no user-generated content shared with others.
9. Target audience: 18 and over (finance).

## 4. Upload

1. Tag a release (`git tag v3.5.0 && git push origin v3.5.0`). CI attaches `Costly-3.5.0.aab` to the GitHub Release.
2. Play Console → Testing → **Internal testing** → upload the `.aab`. Add yourself as a tester and install from the Play link to confirm Google Sign-In and notifications on a real device.
3. Run the free **pre-launch report** from the internal test.
4. Promote to production.

## Before the first production release (recommended)

- Firebase Crashlytics, or you will not know about crashes.
- App Check with Play Integrity once no sideloaded builds remain in use.
- Restrict the Cloudinary upload preset: max size, image formats only, folder lock.
