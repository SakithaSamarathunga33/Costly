import '../models/transaction_model.dart';
import '../models/wallet_model.dart';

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

/// [walletBalance] for every wallet in one pass over [txs], keyed by wallet
/// id. A row naming a wallet that is not in [wallets] counts for nobody.
Map<String, double> walletBalances(
    List<WalletModel> wallets, Iterable<TransactionModel> txs) {
  final balances = {for (final w in wallets) w.id: w.openingBalance};
  final defaults = [
    for (final w in wallets)
      if (w.isDefault) w.id
  ];
  void add(String? id, double amount) {
    if (id == null) {
      for (final d in defaults) {
        balances[d] = balances[d]! + amount;
      }
    } else if (balances.containsKey(id)) {
      balances[id] = balances[id]! + amount;
    }
  }

  for (final t in txs) {
    if (t.isTransfer) {
      add(t.walletId, -t.amount);
      if (t.toWalletId != null) add(t.toWalletId, t.amount);
    } else {
      add(t.walletId, t.signedAmount);
    }
  }
  return balances;
}
