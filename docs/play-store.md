# Play Store launch checklist

What the code already does and what only you can do in the consoles. Work top to bottom.

## Done in the repo

- Package id is `com.sakithasamarathunga.costly` (`android/app/build.gradle.kts`, Kotlin sources moved to `com/sakithasamarathunga/costly/`).
- In-app APK updater removed, along with `REQUEST_INSTALL_PACKAGES`.
- Reminders use inexact alarms; `USE_EXACT_ALARM` removed.
- `targetSdk` follows Flutter's default (36 on Flutter 3.47), which meets the Play minimum.
- All user data stays on the device; Firebase, Google Sign-In and Cloudinary are gone, and the `INTERNET` permission is removed.
- Privacy policy and data-deletion page in `docs/`; the policy is linked from Profile → About.
- CI builds `Costly-x.y.z.aab` next to the APK on every tag.

## 1. Close the old Firebase project

The app no longer uses Firebase. Once no old builds are in use, lock the old database with the deny-all rules in this repo, then delete the project in the Firebase console if you don't want it:

```bash
firebase deploy --only firestore:rules --project costly-fe754
```

## 2. GitHub Pages (done)

Enabled with `gh api -X POST repos/SakithaSamarathunga33/Costly/pages` (branch `main`, folder `/docs`) on 25 September 2026. The account's custom domain makes the site `https://costly.sakitha.com/`; the github.io address redirects there. The site builds on each push to `main`, so these resolve once `docs/` is pushed:

- https://costly.sakitha.com/privacy-policy
- https://costly.sakitha.com/delete-account

## 3. Play Console

1. Create the app. Category **Finance**, free, no ads.
2. **App integrity → App signing**: accept Play App Signing. Upload key = the CI keystore. Nothing else depends on the signing certificate now that Google Sign-In is gone.
3. **Store listing**: name "Costly", short and full description, 512 px icon, 1024×500 feature graphic, at least 4 phone screenshots (dark mode).
4. **Privacy policy** URL from step 2.
5. **Data safety** form. Answers that match the code:
   - Does the app collect or share any required user data: **No**. Everything stays on the device and the app has no internet permission. A backup goes only where the user sends it through the system share sheet.
   - Check this is still true before answering: the merged release manifest must have no `android.permission.INTERNET`.
6. **Account deletion** section: the app has no accounts, so answer that users cannot create one.
7. **Permissions declaration**: none of the sensitive ones remain. `POST_NOTIFICATIONS`, `USE_BIOMETRIC`, `RECEIVE_BOOT_COMPLETED` need no declaration.
8. **Content rating** questionnaire: finance app, no user-generated content shared with others.
9. Target audience: 18 and over (finance).
10. **Financial features** declaration (App content): a personal budgeting / expense tracker. It offers no loans, credit, payments or trading; pay-later plans are only tracked.
11. The app now shows the real Koko / Mintpay / Payzy and bank logos (owner's decision, accepting the trademark risk). Keep them out of the store screenshots, title and short description, and say "Costly is not affiliated with these banks or providers" in the full description. If a company complains, removing its logo is a one-line change in `kPayLaterProviders` / `kBankLogos`.

## 4. Upload

1. Tag a release (`git tag v3.5.0 && git push origin v3.5.0`). CI attaches `Costly-3.5.0.aab` to the GitHub Release.
2. Play Console → Testing → **Internal testing** → upload the `.aab`. Add yourself as a tester and install from the Play link to confirm setup, backup and restore, and notifications on a real device.
3. Run the free **pre-launch report** from the internal test.
4. **Closed testing:** a personal developer account created after November 2023 must run a closed test with at least 12 opted-in testers for 14 days in a row before it can apply for production access. Organisation accounts skip this.
5. Apply for production access, then promote the release to production.

## Later: bank SMS on Play

The Play build (`--flavor play`) has no `READ_SMS`; only the GitHub APK reads bank SMS. To bring it to Play:

1. Move the permission from `android/app/src/github/AndroidManifest.xml` into the Play build as well, and drop the CI check that rejects `READ_SMS` in the bundle.
2. Play Console → App content → **Sensitive permissions → SMS and Call Log**: declare *SMS-based money management*, explain that SMS is core to tracking spending, and attach a short video of the opt-in switch, the permission prompt and the review inbox.
3. Update the Data safety form: SMS is read and processed on the device only, not collected or shared.
4. Expect a slower review; a rejection blocks the update, not the live app.

## Before the first production release (recommended)

- Do a full backup and restore between two real phones.
- With no crash reporting and no internet permission you will only hear about crashes from Play Console's Android vitals, so check those after launch.
