# Receipts and Split Bills Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Attach a receipt photo (Cloudinary, public link) to any transaction, and split one expense bill into several category parts saved as linked transactions.

**Architecture:**
- `TransactionModel` gains optional `receiptUrl` and `splitId`.
- The form collects a picked receipt `XFile` and, for new expenses, a list of `SplitPart`s. The add and edit screens upload the receipt on Save, then write one transaction, or one batch of linked transactions for a split.
- Activity marks split parts and receipts. Deleting a split part asks "this part" or "whole bill".

**Tech Stack:** Flutter 3.47, `provider`, `cloud_firestore`, `image_picker`, `http` (the existing `CloudinaryService`), `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-09-24-receipts-and-splits-design.md` (approved by the owner on 2026-09-25, including the "no grouped row in Activity" simplification).

## Global Constraints

- Receipts: Cloudinary unsigned preset, folder `costly/receipts`, picked at `maxWidth: 1600`, `imageQuality: 70`. Never add an API secret.
- The Receipt pill is hidden when `CloudinaryService.isConfigured` is false.
- Upload happens on Save, not on pick. If the upload fails, the transaction still saves, and the toast reads `Saved — receipt not attached`.
- Split is for **new expenses only**. It needs 2 or more parts, and the parts must sum to the total to the cent.
- Split parts share `splitId`, title, date, notes, tags and `receiptUrl`. All Firestore writes go through `committed()`.
- Older docs without the new fields must still load. `toMap` omits null fields.
- Icons: `Symbols.*_rounded` only. Expense amounts keep the "−" sign and are never red.
- Flutter is `C:\flutter\bin\flutter.bat`. `flutter analyze` must show nothing beyond the existing `avoid_print` infos. The full suite must be green before each commit.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 (1M context) <noreply@anthropic.com>`. Do not push.

## Review Focus

1. **Switching the type to Income while splitting** must leave split mode, so an income never saves as a split. Test in Task 4.
2. **Float sums:** parts 0.1 + 0.2 against a total of 0.3 must count as exact. Test in Task 2.
3. **Undo after deleting a whole split bill** must bring back every part with the same `splitId` and `receiptUrl`. `restoreTransactions` passes both fields; test in Task 3 through `TransactionService.addTransaction`'s parameters. (This is a provider path, so the reviewer checks it by reading the code.)
4. **Removing a receipt in the edit sheet** must actually clear `receiptUrl` in Firestore (`FieldValue.delete()`), not leave the old link. Test in Task 3 via the update map builder.
5. **A failed upload** must not block the save. `uploadReceiptOrNull` returns null on any exception. Test in Task 5.

---

### Task 1: Model fields

**Files:**
- Modify: `lib/models/transaction_model.dart`
- Test: `test/models/transaction_model_test.dart` (create)

**Interfaces:**
- Produces:
  - `TransactionModel({..., String? receiptUrl, String? splitId})` and the fields `receiptUrl` and `splitId`.
  - `copyWith(..., Object? receiptUrl = keep)`, where passing `null` clears the receipt.
  - `static const Object keep`.

- [ ] **Step 1: Failing tests**

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel _tx({String? receiptUrl, String? splitId}) => TransactionModel(
      id: 't1', userId: 'u', title: 'Keells', amount: 5000, type: 'expense',
      category: 'Food', date: DateTime(2026, 9, 20),
      receiptUrl: receiptUrl, splitId: splitId,
    );

void main() {
  test('receiptUrl and splitId round-trip through Firestore maps', () {
    final t = _tx(receiptUrl: 'https://res.cloudinary.com/x/r.jpg', splitId: 's1');
    final back = TransactionModel.fromMap(t.toMap(), 't1');
    expect(back.receiptUrl, t.receiptUrl);
    expect(back.splitId, 's1');
  });

  test('an older doc without the fields still loads', () {
    final back = TransactionModel.fromMap({
      'userId': 'u', 'title': 'Old', 'amount': 10, 'type': 'expense',
      'category': 'Food', 'date': Timestamp.fromDate(DateTime(2025, 1, 1)),
    }, 'old');
    expect(back.receiptUrl, isNull);
    expect(back.splitId, isNull);
  });

  test('toMap leaves out unset fields', () {
    final m = _tx().toMap();
    expect(m.containsKey('receiptUrl'), isFalse);
    expect(m.containsKey('splitId'), isFalse);
  });

  test('copyWith keeps the receipt unless told otherwise, and null clears it', () {
    final t = _tx(receiptUrl: 'https://r');
    expect(t.copyWith(title: 'x').receiptUrl, 'https://r');
    expect(t.copyWith(receiptUrl: null).receiptUrl, isNull);
    expect(t.copyWith(title: 'x').splitId, t.splitId);
  });
}
```

- [ ] **Step 2: Run the tests.** `flutter test test/models/transaction_model_test.dart`. Expected: compile error (`receiptUrl` is not defined).
- [ ] **Step 3: Implement.**
  - Add `final String? receiptUrl; final String? splitId;` and the constructor params.
  - `fromMap`: `receiptUrl: map['receiptUrl'] as String?, splitId: map['splitId'] as String?`.
  - `toMap`: add `if (receiptUrl != null) 'receiptUrl': receiptUrl, if (splitId != null) 'splitId': splitId,`.
  - `copyWith`: add `Object? receiptUrl = keep` and write `receiptUrl: identical(receiptUrl, keep) ? this.receiptUrl : receiptUrl as String?, splitId: splitId,`. Also add `static const Object keep = Object();`.
- [ ] **Step 4: Run the tests.** Expected: pass, and the full suite is green.
- [ ] **Step 5: Commit.** `feat: transactions carry receiptUrl and splitId`

---

### Task 2: Split arithmetic

**Files:**
- Create: `lib/utils/split.dart`
- Test: `test/utils/split_test.dart`

**Interfaces:**
- Produces:
  - `class SplitPart { const SplitPart(this.category, this.amount); final String category; final double amount; }`
  - `double splitRemaining(double total, Iterable<double> parts)`: returns the total minus the sum of the parts, rounded to cents.
  - `bool splitIsValid(double total, List<SplitPart> parts)`: true when there are 2 or more parts, every part is above 0, every part has a category, and the remainder is 0.

- [ ] **Step 1: Failing tests**

```dart
import 'package:expense_tracker/utils/split.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('remaining is what is left to assign', () {
    expect(splitRemaining(5000, [3500]), 1500);
    expect(splitRemaining(5000, [3500, 1500]), 0);
    expect(splitRemaining(5000, [3500, 2000]), -500);
  });

  test('float noise rounds to cents', () {
    expect(splitRemaining(0.3, [0.1, 0.2]), 0);
    expect(splitRemaining(100, [33.33, 33.33, 33.34]), 0);
  });

  test('valid only with two or more positive, categorised parts summing exactly', () {
    expect(splitIsValid(5000, const [SplitPart('Food', 3500), SplitPart('Home', 1500)]), isTrue);
    expect(splitIsValid(5000, const [SplitPart('Food', 5000)]), isFalse);
    expect(splitIsValid(5000, const [SplitPart('Food', 3500), SplitPart('Home', 1000)]), isFalse);
    expect(splitIsValid(5000, const [SplitPart('Food', 5000), SplitPart('Home', 0)]), isFalse);
    expect(splitIsValid(5000, const [SplitPart('', 2500), SplitPart('Home', 2500)]), isFalse);
  });
}
```

- [ ] **Step 2: Run the tests.** Expected: compile error (the file does not exist).
- [ ] **Step 3: Implement.**

```dart
/// One category's share of a split bill.
class SplitPart {
  const SplitPart(this.category, this.amount);
  final String category;
  final double amount;
}

/// Total minus the parts, rounded to cents so 0.1 + 0.2 against 0.3 is 0.
double splitRemaining(double total, Iterable<double> parts) =>
    ((total - parts.fold(0.0, (s, p) => s + p)) * 100).round() / 100;

/// A split can be saved with 2+ positive, categorised parts summing exactly.
bool splitIsValid(double total, List<SplitPart> parts) =>
    parts.length >= 2 &&
    parts.every((p) => p.amount > 0 && p.category.isNotEmpty) &&
    splitRemaining(total, parts.map((p) => p.amount)) == 0;
```

- [ ] **Step 4: Run the tests.** Expected: pass.
- [ ] **Step 5: Commit.** `feat: split-bill arithmetic`

---

### Task 3: Service, provider and delete choice

**Files:**
- Modify: `lib/services/transaction_service.dart` (`addTransaction`, `updateTransaction`, and a new `addSplitTransactions`)
- Modify: `lib/providers/transaction_provider.dart` (`addExpense`, `addIncome`, `restoreTransactions`, and a new `addSplitExpense` and `splitParts`)
- Create: `lib/widgets/transactions/split_delete_dialog.dart`
- Modify: `lib/screens/edit_transaction.dart` (`_delete`), `lib/screens/transactions_history.dart` (`onSwipeDelete`)
- Test: `test/services/transaction_update_map_test.dart`, `test/widgets/transactions/split_delete_dialog_test.dart`

**Interfaces:**
- Consumes: `TransactionModel.receiptUrl` and `splitId` (Task 1), and `SplitPart` (Task 2).
- Produces:
  - `TransactionService.addTransaction(..., String? receiptUrl, String? splitId)`
  - `static Map<String, dynamic> TransactionService.updateMap(TransactionModel t)`, which writes `'receiptUrl': t.receiptUrl ?? FieldValue.delete()`
  - `Future<List<TransactionModel>> TransactionService.addSplitTransactions({userId, title, parts, date, notes, tags, receiptUrl})`, one batch sharing a new `splitId`
  - `TransactionProvider.addExpense/addIncome(..., String? receiptUrl)`
  - `Future<bool> TransactionProvider.addSplitExpense({userId, title, List<SplitPart> parts, date, notes, tags, receiptUrl})`
  - `List<TransactionModel> TransactionProvider.splitParts(String splitId)`
  - `enum SplitDeleteChoice { part, bill }`
  - `Future<SplitDeleteChoice?> showSplitDeleteChoice(BuildContext, {required int parts})`

- [ ] **Step 1: Failing tests.**

`test/services/transaction_update_map_test.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel _tx(String? url) => TransactionModel(
    id: 't', userId: 'u', title: 'x', amount: 1, type: 'expense',
    category: 'Food', date: DateTime(2026, 9, 1), receiptUrl: url);

void main() {
  test('an update writes the receipt link when there is one', () {
    expect(TransactionService.updateMap(_tx('https://r'))['receiptUrl'], 'https://r');
  });

  test('a removed receipt deletes the field instead of leaving the old link', () {
    expect(TransactionService.updateMap(_tx(null))['receiptUrl'], FieldValue.delete());
  });
}
```

`test/widgets/transactions/split_delete_dialog_test.dart` pumps a `MaterialApp(theme: AppTheme.dark)` whose button calls `showSplitDeleteChoice(context, parts: 3)` and stores the result. Test cases:
- It shows `This part` and `Whole bill (3 parts)`.
- Tapping each returns `SplitDeleteChoice.part` or `SplitDeleteChoice.bill`.
- Tapping `Cancel` returns null.

- [ ] **Step 2: Run the tests.** Expected: compile errors (`updateMap` and `showSplitDeleteChoice` are undefined).
- [ ] **Step 3: Implement.**
  - **`updateMap` and `updateTransaction`:** `updateMap` returns the existing update fields plus `'receiptUrl': t.receiptUrl ?? FieldValue.delete()`. `updateTransaction` uses `updateMap`.
  - **`addTransaction`:** takes `receiptUrl` and `splitId` and passes them to the model.
  - **`addSplitTransactions`:** runs `final splitId = _transactions.doc().id;`. For each part it builds a `TransactionModel` with its own `doc()` id, the part's category and amount, and the shared fields, and does `batch.set`. Then `await committed(batch.commit());` and returns the models.
  - **Provider:**
    - `addExpense` and `addIncome` forward `receiptUrl`.
    - `addSplitExpense` validates with `splitIsValid(total, parts)` (throws `Exception('Split parts must add up to the total')` otherwise), inserts all the rows, sorts, notifies and returns true. On an exception it sets `_error` and returns false, the same pattern as `addExpense`.
    - `splitParts(id)` returns `_transactions.where((t) => t.splitId == id).toList()`.
    - `restoreTransactions` passes `receiptUrl: t.receiptUrl, splitId: t.splitId`.
  - **`showSplitDeleteChoice`:** `showAppBottomSheet` with the title `Delete split bill?`, two rows (`This part`, `Whole bill ($parts parts)` in danger ink) and a `Cancel` text button.
  - **Edit screen `_delete`:**
    - If `transaction.splitId != null` and more than one part is still loaded, ask `showSplitDeleteChoice` instead of `showConfirmDialog`.
    - For `bill`, delete `splitParts(id)` with `deleteTransactions`. Undo restores the whole list, and the toast reads `Split bill deleted`.
    - For `part`, keep the current single-delete path.
  - **History `onSwipeDelete`:** the same choice for split parts. It goes through a private `_deleteWithSplitChoice(tx, txProvider)` on the history state, so both paths read the same.
- [ ] **Step 4: Run the tests.** Expected: pass, and the full suite is green.
- [ ] **Step 5: Commit.** `feat: save split bills and receipts; ask before deleting a split part`

---

### Task 4: Form (receipt pill and split editor)

**Files:**
- Create: `lib/widgets/transactions/split_editor.dart`
- Modify: `lib/widgets/transactions/transaction_form.dart`
- Modify: `lib/widgets/transactions/transaction_form_host.dart` (pass `receiptsEnabled: CloudinaryService.isConfigured` and `pickReceipt`)
- Test: `test/widgets/transactions/transaction_form_test.dart` (append)

**Interfaces:**
- Consumes: `SplitPart`, `splitRemaining`, `splitIsValid` (Task 2).
- Produces:
  - `TransactionFormResult` gains `XFile? receiptFile`, `String? receiptUrl` (the existing link that is kept, or null), and `List<SplitPart>? split`.
  - `TransactionForm` gains `bool receiptsEnabled = false` and `Future<XFile?> Function(ImageSource source)? pickReceipt`.

- [ ] **Step 1: Failing tests** (appended to the form test). The `_host` gets `receiptsEnabled` and `pickReceipt` params that pass through.
  - `the Receipt pill is hidden when receipts are not configured`: pump with `receiptsEnabled: false` and expect `find.text('Receipt')` to find nothing.
  - `a picked receipt reaches the result`:
    - Pump with `receiptsEnabled: true` and `pickReceipt: (_) async => XFile.fromData(Uint8List(4), name: 'r.jpg')`.
    - Enter a title, key `50`, tap `Receipt`, then `Choose from gallery`, then Save.
    - Expect `result.receiptFile!.name == 'r.jpg'`.
  - `editing keeps the existing receipt link`: `initial` has `receiptUrl: 'https://r'`. Save and expect `result.receiptUrl == 'https://r'` and `result.receiptFile == null`.
  - `removing the receipt clears the link`: the same initial, tap `Receipt`, then `Remove`, then Save, and expect `result.receiptUrl` to be null.
  - `split cannot save until the parts add up`:
    - Title, key `5000`, tap `Split`.
    - The editor shows two rows prefilled with the first two categories. Enter `3500` in part 1 and `1000` in part 2.
    - Expect the text `Rs 500 left to assign` (the currency symbol used by `_host`), then tap Save and expect `onSubmit` not to be called.
    - Change part 2 to `1500`, tap Save, and expect `result.split` to have length 2 with amounts `[3500, 1500]`.
  - `switching to income leaves split mode`: `allowTypeSwitch: true`, tap `Split`, switch to Income, and expect `find.byType(SplitEditor)` to find nothing and the result's `split` to be null.
- [ ] **Step 2: Run the tests.** Expected: fail.
- [ ] **Step 3: Implement.**
  - **`SplitEditor`:**
    - It is a `StatefulWidget` taking `total`, `options` (`List<CategoryOption>`), `currencySymbol` and `onChanged(List<SplitPart>)`.
    - It shows rows of a category `DropdownButton` and an amount `AppTextField` with `keyboardType: TextInputType.numberWithOptions(decimal: true)`, plus a remove button (only when there are more than 2 rows) and an `Add part` button.
    - Below the rows is a status line: `"$currencySymbol ${remaining} left to assign"`, `"$currencySymbol ${-remaining} over the total"`, or `"Adds up"`, formatted with `NumberFormat('#,##0.##')`.
  - **Form:**
    - `_splitting` state. The `Split` `DetailPill` is shown only when `_type == 'expense' && widget.initial == null`, and toggles `_splitting`.
    - While splitting, `SplitEditor` replaces `CategorySelector`.
    - Changing `_type` sets `_splitting = false`.
    - `_submit`: when splitting, parse the total and require `splitIsValid`, else toast `Split parts must add up to the total`. The result carries `split`, and `category` is the first part's category.
  - **Receipt `DetailPill`** (`Symbols.receipt_long_rounded`), only when `receiptsEnabled`:
    - Tapping opens `showAppBottomSheet` with `Take photo`, `Choose from gallery`, and, when `_receiptFile != null || _receiptUrl != null`, `View` and `Remove`.
    - `View` pushes a `MaterialPageRoute` to a full-screen `InteractiveViewer`, with `Image.network(_receiptUrl!)` or `Image.memory(await file.readAsBytes())`.
    - The pill is active when there is a receipt.
  - **`_snap()`** includes `_receiptFile?.name`, `_receiptUrl`, `_splitting`, so leaving with unsaved receipt or split changes still asks.
  - **Host:** passes `pickReceipt: (s) => ImagePicker().pickImage(source: s, maxWidth: 1600, imageQuality: 70)`.
- [ ] **Step 4: Run the tests.** Expected: pass, and the full suite is green.
- [ ] **Step 5: Commit.** `feat: receipt pill and split editor in the transaction form`

---

### Task 5: Upload on save, and tiles

**Files:**
- Create: `lib/utils/receipt_upload.dart`
- Modify: `lib/screens/add_expense.dart`, `lib/screens/add_income.dart`, `lib/screens/edit_transaction.dart` (`_submit`)
- Modify: `lib/widgets/money/transaction_tile.dart`, `lib/widgets/transactions/transaction_grouped_sliver.dart`
- Test: `test/utils/receipt_upload_test.dart`, `test/widgets/money/transaction_tile_test.dart` (create, or append if it exists)

**Interfaces:**
- Consumes: the Task 4 result fields, and `addSplitExpense` and `receiptUrl` from Task 3.
- Produces:
  - `Future<String?> uploadReceiptOrNull(XFile? file, Future<String?> Function(XFile) upload)`: returns null for a null file and never throws.
  - `TransactionTile(..., bool split = false, bool hasReceipt = false)`.

- [ ] **Step 1: Failing tests.**

```dart
// test/utils/receipt_upload_test.dart
import 'dart:typed_data';
import 'package:expense_tracker/utils/receipt_upload.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  final file = XFile.fromData(Uint8List(4), name: 'r.jpg');

  test('no file means no upload and no link', () async {
    var calls = 0;
    expect(await uploadReceiptOrNull(null, (_) async { calls++; return 'x'; }), isNull);
    expect(calls, 0);
  });

  test('returns the uploaded link', () async {
    expect(await uploadReceiptOrNull(file, (_) async => 'https://r'), 'https://r');
  });

  test('a failed upload gives null instead of blocking the save', () async {
    expect(await uploadReceiptOrNull(file, (_) async => throw Exception('offline')), isNull);
  });
}
```

For the tile tests, `TransactionTile(split: true, hasReceipt: true, ...)` shows the text `Split` and the icon `Symbols.receipt_long_rounded`; the defaults show neither.

- [ ] **Step 2: Run the tests.** Expected: fail.
- [ ] **Step 3: Implement.**
  - **`uploadReceiptOrNull`:** `if (file == null) return null; try { return await upload(file); } catch (e) { debugPrint('Receipt upload: $e'); return null; }`
  - **Add screens:**
    - `final url = await uploadReceiptOrNull(r.receiptFile, (f) => CloudinaryService().uploadImage(f, folder: 'costly/receipts'));` and `final receiptLost = r.receiptFile != null && url == null;`.
    - For a split, call `addSplitExpense(parts: r.split!, receiptUrl: url, ...)`; otherwise the existing call with `receiptUrl: url`.
    - After a successful save with `receiptLost`, show the toast `Saved — receipt not attached` (`isError: true`) before the success overlay.
    - The success overlay caption for a split is `'${r.split!.length} categories · ${_dayLabel(r.date)}'`.
  - **Edit `_submit`:** `url = r.receiptFile != null ? await uploadReceiptOrNull(...) ?? transaction.receiptUrl : r.receiptUrl`, then `copyWith(receiptUrl: url)`. If a new file failed to upload, the old link is kept and the toast warns.
  - **Tile:**
    - After the title, show a small `Split` chip: `labelSmall`, `lavender` ink on `surfaceVariant`, radius 6, padding h6/v2.
    - When `hasReceipt`, show `Icon(Symbols.receipt_long_rounded, size: 14, color: textSecondary)`.
    - The semantics label gains `, split` and `, has receipt`.
  - **Grouped sliver:** pass `split: tx.splitId != null` and `hasReceipt: tx.receiptUrl != null`.
- [ ] **Step 4: Run the tests.** Expected: pass, the full suite is green, and `flutter build apk --debug` succeeds.
- [ ] **Step 5: Commit.** `feat: upload receipts on save; mark split parts and receipts in lists`

---

### Task 6: Docs

- [ ] Update `CLAUDE.md`:
  - A new **Receipts & Split Bills** section: the fields, upload on save, public links that are never deleted, split as linked rows, the delete choice, and new expenses only.
  - Mention `receiptUrl` and `splitId` under Transaction Tags / the model.
- [ ] Update the handoff: E is done, with commit IDs.
- [ ] Commit `docs: receipts and split bills`.
