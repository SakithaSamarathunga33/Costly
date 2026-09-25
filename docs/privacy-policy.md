---
title: Costly Privacy Policy
---

# Costly Privacy Policy

**Last updated: 25 September 2026**

Costly is a personal finance app for Android, built and published by Sakitha Samarathunga, an independent solo developer ("I", "me"). This policy explains what data the app collects, why, where it is stored, and how you can delete it.

## What I collect

| Data | Why | Where it is stored |
|---|---|---|
| Email address, display name and, if you sign in with Google, your Google account's basic profile | To create and secure your account | Firebase Authentication (Google) |
| The financial records you enter: transactions, categories, budgets, recurring templates, savings goals, debts, pay-later plans and wallets | This is the app's purpose | Cloud Firestore (Google), in a document set only your account can read or write |
| Profile photo and receipt photos, only if you choose to add them | To show them in the app | Cloudinary (image hosting). Receipt images are stored at an unlisted public link |
| Preferences such as theme, currency, reminder time and app-lock setting | To remember your choices | On your device only |

I do not collect your location, contacts, SMS, bank credentials or advertising identifiers. The app has no ads and no analytics SDK.

## What I do not do

- I never sell or share your data with third parties for marketing.
- I do not read your bank accounts or messages. Every record in Costly is typed in by you.
- Biometric unlock (fingerprint or face) is handled entirely by your phone. Costly only receives a yes or no.

## Service providers

Your data is processed by these providers on my behalf:

- **Google Firebase** (Authentication, Cloud Firestore) — account and financial records. Encrypted in transit and at rest. See [Google's privacy policy](https://policies.google.com/privacy).
- **Cloudinary** — profile and receipt photos. See [Cloudinary's privacy policy](https://cloudinary.com/privacy).

## Notifications

If you turn them on, the app schedules reminders on your device (daily logging reminder, budget alerts, pay-later installment reminders). These are local notifications; no data leaves your phone for them.

## Data retention and deletion

Your data stays as long as your account exists. You can:

- **Erase all data** from Profile → Erase all data, keeping your account.
- **Delete your account** from Profile → Delete account. This removes all your records from Firestore and then deletes your Firebase Authentication account.
- **Request deletion without the app** using the [data deletion page](delete-account).

Photos uploaded to Cloudinary are removed within 30 days of an account deletion request.

## Children

Costly is not directed at children under 13, and I do not knowingly collect data from them.

## Changes

I will update this page and the date above when the policy changes.

## Contact

Questions or deletion requests: **devsakitha@gmail.com**
