import '../models/sms_item.dart';
import '../models/wallet_model.dart';
import '../providers/transaction_provider.dart';

/// The most one alert may book without a tap, by the app's currency (about a
/// day's big spend, not a salary). Anyone can send an SMS under a bank's
/// sender id, so bigger ones wait for review.
const Map<String, double> kAutoAddMaxByCurrency = {
  'LKR': 100000,
  'INR': 30000,
  'JPY': 75000,
  'USD': 500,
  'EUR': 500,
  'GBP': 500,
  'AUD': 500,
  'CAD': 500,
  'SGD': 500,
};

/// For a currency not in the table: low, so it errs towards a tap.
const double kAutoAddMaxDefault = 500;

double autoAddCeiling(String currency) =>
    kAutoAddMaxByCurrency[currency] ?? kAutoAddMaxDefault;

/// Alerts dated more than this after now are forged or misread.
const Duration kAutoAddMaxFuture = Duration(days: 1);

final _bookedCache = Expando<(int, BookedIndex)>();

/// The booked rows as a [BookedIndex], rebuilt only when [tx] changed (its
/// `version` moves on every notify), so every row and every auto-add pass
/// share one.
BookedIndex bookedIndexOf(TransactionProvider tx) {
  final cached = _bookedCache[tx];
  if (cached != null && cached.$1 == tx.version) return cached.$2;
  final index = BookedIndex(tx.allTransactions);
  _bookedCache[tx] = (tx.version, index);
  return index;
}

/// The wallet a bank alert belongs to, or null when none or more than one
/// fits. Only wallets linked to the alert's bank count. A wallet with account
/// digits (3+) must match the alert's by suffix (BOC shows 3, a user may type
/// 4); one with an exact match wins over unnumbered wallets at the same bank.
/// An alert without digits only goes to a bank's one and only wallet.
WalletModel? walletForAlert(SmsItem item, List<WalletModel> wallets) {
  final sameBank = wallets.where((w) => w.bank == item.bank).toList();
  if (item.account == null) {
    return sameBank.length == 1 ? sameBank.single : null;
  }
  final numbered = sameBank
      .where((w) => w.account != null && _sameAccount(w.account!, item.account))
      .toList();
  if (numbered.length == 1) return numbered.single;
  if (numbered.length > 1) return null;
  final unnumbered = sameBank.where((w) => w.account == null).toList();
  return unnumbered.length == 1 ? unnumbered.single : null;
}

bool _sameAccount(String wallet, String? alert) =>
    alert != null &&
    wallet.length >= 3 &&
    alert.length >= 3 &&
    (wallet.endsWith(alert) || alert.endsWith(wallet));

/// Whether [item] may be booked without the user's tap: auto-add is on
/// ([since] is when it was turned on), the alert is still pending, came after
/// that (and not after [now] + [kAutoAddMaxFuture]), was read from a known
/// bank format, is in the app's currency, is not over [autoAddCeiling], and
/// does not look like something already entered by hand.
bool canAutoAdd(
  SmsItem item, {
  required DateTime? since,
  required String homeCurrency,
  required BookedIndex booked,
  DateTime? now,
}) =>
    since != null &&
    item.status == SmsStatus.pending &&
    !item.date.isBefore(since) &&
    !item.date.isAfter((now ?? DateTime.now()).add(kAutoAddMaxFuture)) &&
    item.confident &&
    item.currency == homeCurrency &&
    item.amount <= autoAddCeiling(item.currency) &&
    !booked.contains(item);
