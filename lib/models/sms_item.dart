import '../services/database_service.dart' show kLocalUserId;
import '../utils/sms_parser.dart';
import '../utils/fx_rates.dart';
import 'transaction_model.dart';

enum SmsStatus { pending, added, ignored }

/// A transaction found in a bank SMS, waiting in the "From SMS" inbox. Only
/// the parsed fields are kept; the message text itself is never stored. The
/// id is the arrival time plus a hash of sender and text, so reading the same
/// SMS again changes nothing, on this phone or after a restore on another
/// (the phone's own SMS row ids repeat across phones).
class SmsItem {
  const SmsItem({
    required this.id,
    required this.bank,
    required this.type,
    required this.amount,
    required this.currency,
    required this.title,
    required this.date,
    this.account,
    this.card = false,
    this.status = SmsStatus.pending,
    this.confident = false,
  });

  factory SmsItem.fromParsed(
          String sender, String body, DateTime receivedAt, SmsTransaction t) =>
      SmsItem(
        id: smsItemId(sender, body, receivedAt),
        bank: t.bank,
        type: t.type,
        amount: t.amount,
        currency: t.currency,
        title: t.title,
        date: t.date,
        account: t.account,
        card: t.card,
        confident: t.confident,
      );

  final String id;

  /// Key in [kSmsBanks].
  final String bank;

  /// `expense` or `income`.
  final String type;
  final double amount;
  final String currency;
  final String title;
  final DateTime date;
  final String? account;

  /// [account] is a card's number (see [SmsTransaction.card]).
  final bool card;
  final SmsStatus status;

  /// Parsed from a known bank format (see [SmsTransaction.confident]).
  final bool confident;

  String get bankName => kSmsBanks[bank] ?? bank;

  /// Throws [FormatException] on a record the app could not use, so a
  /// damaged or hand-made backup is refused instead of seeding the inbox.
  factory SmsItem.fromMap(Map<String, dynamic> map, String id) {
    final status = SmsStatus.values.asNameMap()[map['status']];
    final type = map['type'];
    final bank = map['bank'];
    final amount = map['amount'];
    final currency = map['currency'];
    final title = map['title'];
    final date = DateTime.tryParse('${map['date']}');
    final account = map['account'];
    final ok = _kIdPattern.hasMatch(id) &&
        status != null &&
        (type == 'expense' || type == 'income') &&
        bank is String &&
        kSmsBanks.containsKey(bank) &&
        amount is num &&
        amount.isFinite &&
        amount > 0 &&
        currency is String &&
        RegExp(r'^[A-Z]{3}$').hasMatch(currency) &&
        title is String &&
        title.isNotEmpty &&
        title.length <= 60 &&
        date != null &&
        (account == null ||
            (account is String && RegExp(r'^\d{1,4}$').hasMatch(account)));
    if (!ok) throw const FormatException('Not an SMS item');
    return SmsItem(
      id: id,
      bank: bank,
      type: type as String,
      amount: amount.toDouble(),
      currency: currency,
      title: title,
      date: date,
      account: account as String?,
      card: map['card'] == true,
      status: status,
      confident: map['confident'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
        'userId': kLocalUserId,
        'bank': bank,
        'type': type,
        'amount': amount,
        'currency': currency,
        'title': title,
        'date': date.toIso8601String(),
        if (account != null) 'account': account,
        if (card) 'card': true,
        'status': status.name,
        'confident': confident,
      };

  /// The charge when it is in another currency than [homeCurrency], else null.
  ForeignCharge? foreignCharge(String homeCurrency) => currency == homeCurrency
      ? null
      : ForeignCharge(currency: currency, amount: amount, home: homeCurrency);

  /// The add sheet's starting values. A charge in another currency than the
  /// app's is converted at the user's [rate] and notes what was charged, since
  /// Costly keeps one currency and the bank's rupee figure is not in the
  /// alert; with no rate, or a result out of range, the amount is left empty.
  TransactionModel toDraft(
      {String? walletId, required String homeCurrency, double? rate}) {
    final foreign = currency != homeCurrency;
    return TransactionModel(
      id: '',
      userId: kLocalUserId,
      title: title,
      amount: !foreign
          ? amount
          : (rate == null ? 0 : convertAtRate(amount, rate) ?? 0),
      type: type,
      category: '',
      date: date,
      notes: foreign ? 'Charged $currency ${amount.toStringAsFixed(2)}' : '',
      walletId: walletId,
    );
  }
}

/// What the inbox hands the add sheet: the draft and, for a charge in another
/// currency, the charge and its rate, so the sheet can show and change it.
class SmsDraft {
  const SmsDraft(this.transaction, {this.foreign});

  final TransactionModel transaction;
  final ForeignCharge? foreign;
}

final _kIdPattern = RegExp(r'^sms_\d+_[0-9a-f]{8}$');

/// `sms_<arrival ms>_<FNV-1a of sender and text>`: stable for one message,
/// unlike the phone's SMS row id.
String smsItemId(String sender, String body, DateTime receivedAt) {
  var hash = 0x811c9dc5;
  for (final unit in '$sender\n$body'.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return 'sms_${receivedAt.millisecondsSinceEpoch}_'
      '${hash.toRadixString(16).padLeft(8, '0')}';
}

/// True when a transaction of the same type and amount is already booked on
/// the same day, so the inbox can say it may be a duplicate. A transfer of
/// that amount counts too: a "credited" alert is often the other end of a
/// transfer the user entered between their own wallets.
bool alreadyBooked(SmsItem item, Iterable<TransactionModel> transactions) =>
    BookedIndex(transactions).contains(item);

/// [alreadyBooked] for many alerts at once: one pass over the transactions,
/// then each lookup is a set hit instead of a scan of every row.
class BookedIndex {
  BookedIndex(Iterable<TransactionModel> transactions) {
    for (final t in transactions) {
      if (t.type == 'transfer') {
        _keys.add(_key('expense', t.date, t.amount));
        _keys.add(_key('income', t.date, t.amount));
      } else {
        _keys.add(_key(t.type, t.date, t.amount));
      }
    }
  }

  final _keys = <String>{};

  bool contains(SmsItem item) =>
      _keys.contains(_key(item.type, item.date, item.amount));

  static String _key(String type, DateTime day, double amount) =>
      '$type|${day.year}-${day.month}-${day.day}|${(amount * 100).round()}';
}
