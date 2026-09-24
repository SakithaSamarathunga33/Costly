import '../models/transaction_model.dart';

/// Balance of one wallet: its opening balance, plus income and minus expenses
/// booked to it, minus transfers out and plus transfers in.
///
/// A row with no `walletId` predates wallets and belongs to the default
/// wallet, so it counts only when [isDefault].
double walletBalance({
  required String walletId,
  required bool isDefault,
  required double openingBalance,
  required Iterable<TransactionModel> txs,
}) {
  bool mine(String? id) => id == walletId || (id == null && isDefault);
  var balance = openingBalance;
  for (final t in txs) {
    if (t.isTransfer) {
      if (mine(t.walletId)) balance -= t.amount;
      if (t.toWalletId == walletId) balance += t.amount;
    } else if (mine(t.walletId)) {
      balance += t.signedAmount;
    }
  }
  return balance;
}
