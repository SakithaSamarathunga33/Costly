import '../models/sms_item.dart';
import '../models/transaction_model.dart';
import '../models/wallet_model.dart';
import '../providers/sms_inbox_provider.dart';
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
/// An alert without digits only goes to a bank's one and only wallet, and so
/// does one that names a card: a card's number is not its account's, so it
/// proves a match but never a mismatch.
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
  if (item.card && sameBank.length == 1) return sameBank.single;
  final unnumbered = sameBank.where((w) => w.account == null).toList();
  return unnumbered.length == 1 ? unnumbered.single : null;
}

/// The other end of a move between two of the user's own wallets: a debit
/// alert in one wallet and a credit alert (or the row the other alert was
/// already booked as) in another. Booked as one transfer, not as spending and
/// income that never happened.
typedef TransferMatch = ({
  SmsItem? partner, // the other alert, still pending
  TransactionModel? booked, // or the row it was already booked as
  String from,
  String to,
});

/// [item], landing in [walletId], is one end of a transfer when exactly one
/// pending alert or [booked] row of the other type, the same amount and day,
/// sits in a different wallet. Two or more candidates is ambiguous: null.
// ponytail: same-day match, so a real expense and income of the same amount
// on the same day in two wallets would pair up; callers ask or tag first.
TransferMatch? transferMatch(
  SmsItem item,
  String walletId, {
  required Iterable<SmsItem> pending,
  required List<WalletModel> wallets,
  required Iterable<TransactionModel> booked,
}) {
  bool pairs(String type, DateTime date, double amount) =>
      type != item.type &&
      (type == 'expense' || type == 'income') &&
      date.year == item.date.year &&
      date.month == item.date.month &&
      date.day == item.date.day &&
      (amount * 100).round() == (item.amount * 100).round();

  final defaultId = wallets.where((w) => w.isDefault).firstOrNull?.id;
  final found = <TransferMatch>[];
  void add(String other, {SmsItem? partner, TransactionModel? row}) {
    if (other == walletId) return;
    final out = item.type == 'expense';
    found.add((
      partner: partner,
      booked: row,
      from: out ? walletId : other,
      to: out ? other : walletId,
    ));
  }

  for (final p in pending) {
    if (p.id == item.id || p.currency != item.currency) continue;
    if (!pairs(p.type, p.date, p.amount)) continue;
    final w = walletForAlert(p, wallets);
    if (w != null) add(w.id, partner: p);
  }
  for (final t in booked) {
    if (!pairs(t.type, t.date, t.amount)) continue;
    final w = t.walletId ?? defaultId;
    if (w != null) add(w, row: t);
  }
  return found.length == 1 ? found.single : null;
}

/// Books [m] as one transfer row (or turns the already-booked other end into
/// it) and clears both alerts from the inbox. False when the write failed;
/// then nothing is cleared.
Future<bool> bookTransfer(
  SmsItem item,
  TransferMatch m, {
  required TransactionProvider tx,
  required SmsInboxProvider inbox,
  required String userId,
  List<String> tags = const [],
}) async {
  final row = m.booked;
  final ok = row == null
      ? await tx.addTransfer(
          userId: userId,
          fromWalletId: m.from,
          toWalletId: m.to,
          amount: item.amount,
          date: item.date,
          tags: tags,
        )
      : await tx.updateTransaction(row.copyWith(
          type: 'transfer',
          title: 'Transfer',
          category: 'Transfer',
          walletId: m.from,
          toWalletId: m.to,
        ));
  if (!ok) return false;
  await inbox.markAdded(item.id);
  if (m.partner != null) await inbox.markAdded(m.partner!.id);
  return true;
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
