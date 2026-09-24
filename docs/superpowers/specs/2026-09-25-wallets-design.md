# Multiple wallets

Date: 2026-09-25
Status: approved by the owner (simplest version: transfers yes, opening
balance yes, one currency, Home shows the total with a row per wallet).
Plan and implementation pre-approved.

## Goal

Track where money sits: Cash, a bank account, a card. Every transaction
belongs to one wallet; money can be moved between wallets without counting
as income or spending.

## Data

- New Firestore collection `wallets`, owner-only like the others:
  `userId`, `name`, `icon` (a `kIconPool` key), `color` (ARGB int),
  `openingBalance`, `isDefault`, `createdAt`.
- `TransactionModel` gains `String? walletId` and, for transfers only,
  `String? toWalletId`. `type` gains the value `'transfer'`.
- `RecurringTransactionModel` gains `String? walletId`.
- **No migration.** A row with `walletId == null` belongs to the default
  wallet. The default wallet ("Main") is created the first time the app loads
  an account that has none, it cannot be deleted, and it stays the default.
  New rows always write their wallet.

## Transfers

One row: `type: 'transfer'`, `walletId` = from, `toWalletId` = to,
`category: 'Transfer'`, a positive amount, an optional note.

- Every income/expense total, chart, budget, report and statement already
  filters on `type == 'income'` or `'expense'`, so transfers fall out of
  them without changes.
- Places that compute a running or lifetime balance from the sign of the type
  now use `TransactionModel.signedAmount` (income +, expense −, transfer 0).
- Transfers are shown with `MoneyType.transfer`: foreground colour, no sign,
  spoken as "transfer".

## Balances

- `walletBalance(wallet, txs, defaultId)` (pure):
  `openingBalance + income − expenses − transfers out + transfers in`, where
  a row with a null wallet counts for the default wallet.
- The app total = lifetime income − expenses + Σ opening balances. The hero
  card, the sparkline and the change percent take `openingBalance` from
  `WalletProvider.totalOpeningBalance`. The home widget uses the same figure.

## UI

- **Add/edit sheet:** a **Wallet** detail pill, shown only when the user has
  more than one wallet. It defaults to the last-used wallet
  (`last_wallet_id` in SharedPreferences), else the default wallet. Split
  parts share the wallet. Editing keeps the stored wallet.
- **Transfer sheet** (`/transfer`): from, to, amount with the keypad, date,
  note. It refuses from == to and amount ≤ 0. Editing a transfer row opens the
  same sheet.
- **Wallets screen** (`/wallets`): the total, one row per wallet (icon,
  name, balance, "Default" chip), a Transfer action, and Add wallet. Tapping a
  row edits it (name, icon, colour, opening balance) through the category
  editor sheet extended with an optional amount field. A wallet can be
  deleted only when it is not the default and has no rows.
- **Home:** when there is more than one wallet, a Wallets card under the stat
  cards lists each wallet's balance, with a Transfer button; tapping the card
  opens `/wallets`.
- **Profile:** a Wallets row under Money tools.
- **Activity:** the filter sheet's type toggle gains **Transfer**, and a
  wallet chip row. Tiles show the wallet in the subtitle when there is more
  than one wallet; a transfer's subtitle reads "Cash → Bank".
- **Recurring:** templates carry a wallet (picker shown when more than one).

## Housekeeping

- `firestore.rules`: a `match /wallets/{id}` block, same shape as `debts`.
- `AuthService._userOwnedCollections` gains `wallets`, so erase-all and
  account deletion remove them. After erase-all, Profile refetches
  `WalletProvider`, which recreates the default wallet.
- Deleting a wallet is refused while it has rows, so no orphaned `walletId`.

## Out of scope

Per-wallet currencies, recurring transfers, a wallet on savings goals or
debts, and a backfill of `walletId` onto old rows.

## Tests

Pure: `walletBalance`, `signedAmount`, day-group net skipping transfers,
`widgetFigures` with an opening balance and transfers, the PDF sign for a
transfer, `MoneyText` for a transfer, model round-trips.
Provider: `ensureDefault` creates "Main" once; `addTransfer` writes one row
and totals exclude it; `balanceSeries` with an opening balance.
Widgets: the Wallet pill hidden with one wallet and the result carrying the
wallet with two; the transfer sheet refusing from == to; the filter's
Transfer option; the layout sweep for the two new screens; routes.
