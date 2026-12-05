import '../models/sms_item.dart';
import '../models/transaction_model.dart';
import '../models/wallet_model.dart';

/// The most one alert may book without a tap, in the app's currency. Anyone
/// can send an SMS under a bank's sender id, so bigger ones wait for review.
const double kAutoAddMaxAmount = 100000;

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
/// that, was read from a known bank format, is in the app's currency, is not
/// over [kAutoAddMaxAmount], and does not look like something already
/// entered by hand.
bool canAutoAdd(
  SmsItem item, {
  required DateTime? since,
  required String homeCurrency,
  required Iterable<TransactionModel> booked,
}) =>
    since != null &&
    item.status == SmsStatus.pending &&
    !item.date.isBefore(since) &&
    item.confident &&
    item.currency == homeCurrency &&
    item.amount <= kAutoAddMaxAmount &&
    !alreadyBooked(item, booked);
