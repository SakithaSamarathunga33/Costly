import '../models/transaction_model.dart';
import '../models/wallet_model.dart';
import 'money_input.dart' show toCents;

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

/// The opening balance that leaves [wallet] holding [current] with the rows
/// already booked to it, so the user can type what is in it now (or start
/// over) without any income or expense being changed.
double openingForBalance(
        double current, WalletModel wallet, Iterable<TransactionModel> txs) =>
    toCents(current -
        walletBalance(
            walletId: wallet.id,
            isDefault: wallet.isDefault,
            openingBalance: 0,
            txs: txs));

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
