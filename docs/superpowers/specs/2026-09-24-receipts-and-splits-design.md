# Receipts and split bills

Date: 2026-09-24
Status: design presented in chat; **awaiting the owner's approval**. After it is
approved, run superpowers:writing-plans on this spec.

## Decisions already made by the owner

- Receipts are stored on **Cloudinary with public links**. Firebase Storage is
  not an option, because it is not on the free tier. Storing receipts in
  Firestore was offered and declined.
- Split bills are stored as **linked rows**: N normal transactions sharing a
  `splitId`. A single row holding a list of parts was declined.

## Receipts

**Model:** `TransactionModel` gains an optional `String? receiptUrl`. It is
absent from older docs, and `fromMap` tolerates it being missing.

**Form** (`lib/widgets/transactions/transaction_form.dart`):
- A fourth `DetailPill`, **Receipt**, joins Date, Note and Tags.
- Tapping it opens a sheet: Take photo, Choose from gallery, and View / Remove
  when a receipt is already set.
- Photos are picked at `maxWidth: 1600` and `imageQuality: 70`, so text on the
  receipt stays readable.
- The pill is hidden when `CloudinaryService.isConfigured` is false.
- `TransactionFormResult` carries the picked `XFile?` and the kept or removed
  URL.

**Upload on Save, not on pick,** so a cancelled sheet leaves no orphan upload.
- Folder: `costly/receipts`, using `CloudinaryService.uploadImage`.
- If the upload fails (for example offline), the transaction still saves
  without the receipt, and a toast says "Saved — receipt not attached".

**Viewing:**
- Transaction tiles with a receipt show a small receipt icon.
- In the edit sheet, the pill shows a thumbnail.
- Tapping the thumbnail opens a full-screen `InteractiveViewer` over
  `Image.network`.

**Accepted limits:**
- Anyone with a link can view that image.
- Removing or replacing a receipt, or deleting the transaction, only clears
  the link. The image stays on Cloudinary, because the app has no API secret
  and must never ship one.

## Split bills (expenses only)

**Model:** `TransactionModel` gains an optional `String? splitId`.

**Form:**
- A **Split** action in the add sheet swaps the single category strip for
  rows of category + amount, plus a live "Rs X left to assign" line.
- Save is enabled only when there are at least 2 parts and they sum exactly to
  the total (to the cent).
- The pure helper `splitRemaining(double total, List<double> parts)` lives in
  `lib/utils/`.

**Saving:**
- One `WriteBatch` (through `committed()`) writes N transactions.
- They share the `splitId`, title, date, notes, tags and `receiptUrl`, and each
  has its own category and amount.
- Budgets, analytics, search and the PDF statement see ordinary rows and need
  no change.

**Activity:**
- Each part shows a small "Split" chip.
- Deleting a part asks: **This part** or **Whole bill (N parts)**.
- Editing a part edits only that part.
- Not built: collapsing a split into a single grouped row in Activity. That was
  proposed as a simplification and is not yet confirmed by the owner.

## Tests

- The model round-trips `receiptUrl` and `splitId`; an old doc without them
  still loads.
- `splitRemaining` covers exact, short and over amounts, and cent rounding.
- Widget tests:
  - The Receipt pill is hidden when Cloudinary is not configured.
  - A split form cannot save until the parts add up.
  - A split save produces N results sharing one `splitId`.
- The delete dialog on a split part offers both choices.

## Firestore

- `firestore.rules` does not lock fields, so the two new fields need no rules
  change. Verify this before shipping.
- Erase-all and account deletion already remove every transaction, and the
  split parts are ordinary transactions, so they go too.
