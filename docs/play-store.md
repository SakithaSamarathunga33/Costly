# Play Store launch checklist

What the code already does and what only you can do in the consoles. Work top to bottom; the Firebase step must come before the first CI build with the new package id.

## Done in the repo

- Package id is `com.sakithasamarathunga.costly` (`android/app/build.gradle.kts`, Kotlin sources moved to `com/sakithasamarathunga/costly/`).
- In-app APK updater removed, along with `REQUEST_INSTALL_PACKAGES`.
- Reminders use inexact alarms; `USE_EXACT_ALARM` removed.
- `targetSdk` follows Flutter's default (36 on Flutter 3.47), which meets the Play minimum.
- Privacy policy and deletion page in `docs/`, linked from Profile → About.
- CI builds `Costly-x.y.z.aab` next to the APK on every tag.

## 1. Firebase: register the new package (done)

Done with the Firebase CLI on 25 September 2026: Android app `1:212715503122:android:506ad263ad16a873cfe2cb` for `com.sakithasamarathunga.costly`, with the CI keystore SHA-1 (`76:58:8F:DC:…`) and the two debug fingerprints the old app had. `google-services.json`, `firebase.json` and `lib/firebase_options.dart` point at it. The old `com.example.expense_tracker` app is still registered so existing sideload installs keep working.

One SHA-1 remains: after step 3.2, add the **Play App Signing** certificate with

```bash
firebase apps:android:sha:create 1:212715503122:android:506ad263ad16a873cfe2cb <sha1-without-colons> --project costly-fe754
```

then re-download the config (`firebase apps:sdkconfig android <app id> -o <file>`) and replace `android/app/google-services.json`.

## 2. GitHub Pages (done)

Enabled with `gh api -X POST repos/SakithaSamarathunga33/Costly/pages` (branch `main`, folder `/docs`) on 25 September 2026. The account's custom domain makes the site `https://sakithasamarathunga33.github.io/Costly/`; the github.io address redirects there. The site builds on each push to `main`, so these resolve once `docs/` is pushed:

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
