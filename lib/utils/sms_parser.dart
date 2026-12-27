/// Reads Sri Lankan bank alert SMS into a transaction suggestion. Pure Dart:
/// the text never leaves the phone and is never stored, only what this
/// returns. Anything it is not sure about returns null, and every result
/// lands in the review inbox; only confident alerts may be auto-added.
///
/// The input is untrusted: anyone can send an SMS under a bank's sender id.
/// So bodies are length-capped before any regex runs, and titles are capped
/// and stripped of digit runs before they are kept.
library;

import 'shops.dart';

/// One parsed bank alert.
class SmsTransaction {
  const SmsTransaction({
    required this.bank,
    required this.type,
    required this.amount,
    required this.currency,
    required this.title,
    required this.date,
    this.account,
    this.card = false,
    this.confident = true,
  });

  /// Key in [kSmsBanks], e.g. `BOC`.
  final String bank;

  /// `expense` or `income`.
  final String type;
  final double amount;

  /// ISO code as the bank wrote it (`LKR`, `USD`).
  final String currency;

  /// Merchant, payment reason, or the bank's own wording when it gives none.
  final String title;
  final DateTime date;

  /// Last digits of the account, when the alert shows them.
  final String? account;

  /// [account] is a card's number, not the account's: they differ, so it
  /// cannot rule a wallet out (see `walletForAlert`).
  final bool card;

  /// Read from a known bank format, not guessed by the fallback. Only these
  /// may be added to a wallet without the user's tap.
  final bool confident;
}

/// The Sri Lankan banks whose alerts the inbox reads, and no others: key → display name. The sender is matched
/// on its letters only, so `PABC ALERTS` finds `PABC`.
const Map<String, String> kSmsBanks = {
  'BOC': 'Bank of Ceylon',
  'HNB': 'HNB',
  'PABC': 'Pan Asia Bank',
  'COMBANK': 'Commercial Bank',
  'SAMPATH': 'Sampath Bank',
  'PEOPLES': "People's Bank",
  'NSB': 'NSB',
  'SEYLAN': 'Seylan Bank',
  'NDB': 'NDB Bank',
  'DFCC': 'DFCC Bank',
  'NTB': 'Nations Trust Bank',
  'HSBC': 'HSBC',
  'SCB': 'Standard Chartered',
  'CARGILLS': 'Cargills Bank',
  'AMANA': 'Amana Bank',
  'UNIONB': 'Union Bank',
  'FRIMI': 'FriMi',
};

/// Other sender spellings for the same bank.
const Map<String, String> _kSenderAliases = {
  'PANASIA': 'PABC',
  'PEOPLESBNK': 'PEOPLES',
  'NATIONSTRUST': 'NTB',
  'STANCHART': 'SCB',
};

/// Every sender prefix the inbox reads, so the native side can drop all
/// other messages before they reach Dart.
List<String> get kSmsSenderPrefixes =>
    [...kSmsBanks.keys, ..._kSenderAliases.keys];

/// Amounts outside this range are a misread, not a transaction.
const double _kMaxAmount = 1e10;

/// Real alerts are under 500 characters; longer ones are refused before a
/// regex can backtrack on them.
const int _kMaxBodyLength = 1000;

const int _kMaxTitleLength = 60;

String? bankForSender(String sender) {
  final letters = sender.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (letters.isEmpty || RegExp(r'^\d+$').hasMatch(letters)) return null;
  for (final e in _kSenderAliases.entries) {
    if (letters.startsWith(e.key)) return e.value;
  }
  for (final key in kSmsBanks.keys) {
    if (letters.startsWith(key)) return key;
  }
  return null;
}

bool isBankSender(String sender) => bankForSender(sender) != null;

// OTPs and PINs in their usual wordings. "OTP" alone is not enough: HNB
// credits end with "DO NOT SHARE ACCOUNT DETAILS /OTP".
final _otp = RegExp(
    r'is your OTP|OTP is|\bOTP\b[:\s]*\d{4,8}\b|\b\d{4,8} as OTP\b|'
    r'\bPIN\b|passcode|security code|one[- ]time password|verification code|'
    r'\buse code \d',
    caseSensitive: false);

// A payment that never happened, whatever the bank's wording around it.
final _declined = RegExp(
    r'\bdeclined\b|\bunsuccessful\b|insufficient (?:funds|balance)|'
    r'\battempted (?:transaction|payment)\b',
    caseSensitive: false);

SmsTransaction? parseBankSms(String sender, String body, DateTime receivedAt) {
  final bank = bankForSender(sender);
  if (bank == null ||
      body.length > _kMaxBodyLength ||
      _otp.hasMatch(body) ||
      _declined.hasMatch(body)) {
    return null;
  }
  final t = _boc(bank, body, receivedAt) ??
      _hnbAlert(bank, body, receivedAt) ??
      _hnbCredit(bank, body, receivedAt) ??
      _panAsia(bank, body, receivedAt) ??
      _comBankCard(bank, body, receivedAt) ??
      _comBankAccount(bank, body, receivedAt) ??
      _fallback(bank, body, receivedAt);
  if (t == null || t.amount <= 0 || t.amount > _kMaxAmount) return null;
  return t;
}

/// How far a date written in the body may sit from the SMS's arrival before
/// it is not believed. Real alerts arrive within minutes; a spoofed one can
/// state any date.
const Duration _kMaxDateSkew = Duration(days: 1);

/// The date as the alert wrote it, or null when a part is out of range:
/// `DateTime` would roll "45.13" over into another month without a word.
DateTime? _exact(int y, int mo, int d, int h, int mi, [int s = 0]) {
  final t = DateTime(y, mo, d, h, mi, s);
  final same = t.year == y &&
      t.month == mo &&
      t.day == d &&
      t.hour == h &&
      t.minute == mi &&
      t.second == s;
  return same ? t : null;
}

double _amount(String s) => double.tryParse(s.replaceAll(',', '')) ?? 0;

String? _lastDigits(String s) {
  final d = RegExp(r'\d+$').firstMatch(s)?.group(0);
  if (d == null) return null;
  return d.length > 4 ? d.substring(d.length - 4) : d;
}

// "POS/ATM Transaction Rs 100.00 From A/C No XXXXXXXXXX228. ..."
final _bocRe =
    RegExp(r'^(.+?)\s+Rs\.?\s*([\d,]+\.\d+)\s+(From|To)\s+A/C No\s*([X*\d]+)');

SmsTransaction? _boc(String bank, String body, DateTime at) {
  final m = _bocRe.firstMatch(body.trim());
  if (m == null) return null;
  final income = m.group(3) == 'To' || m.group(1)!.contains('Credit');
  return SmsTransaction(
    bank: bank,
    type: income ? 'income' : 'expense',
    amount: _amount(m.group(2)!),
    currency: 'LKR',
    title: _title(m.group(1)!, bank, income),
    date: at,
    account: _lastDigits(m.group(4)!),
  );
}

// "HNB SMS ALERT:INTERNET, Account:1220***4891,Location:MOBITEL (PVT) LTD,
// LK,Amount(Approx.):499.00 LKR,Av.Bal:...,Date:02.12.26,Time:14:44, ..."
final _hnbAlertRe = RegExp(
    r'SMS ALERT:.*?ccount:\s*([X*\d]+),\s*Location:(.*?),\s*[A-Z]{2},\s*'
    r'Amount\(Approx\.\):\s*([\d,]+\.\d+)\s*([A-Z]{3}).*?'
    r'Date:(\d\d)\.(\d\d)\.(\d\d),\s*Time:(\d\d):(\d\d)',
    dotAll: true);

SmsTransaction? _hnbAlert(String bank, String body, DateTime at) {
  final m = _hnbAlertRe.firstMatch(body);
  if (m == null) return null;
  int g(int i) => int.parse(m.group(i)!);
  final stated = _exact(2000 + g(7), g(6), g(5), g(8), g(9));
  if (stated == null) return null;
  final trusted = stated.difference(at).abs() <= _kMaxDateSkew;
  return SmsTransaction(
    bank: bank,
    type: 'expense',
    amount: _amount(m.group(3)!),
    currency: m.group(4)!,
    title: _title(m.group(2)!, bank, false),
    date: trusted ? stated : at,
    account: _lastDigits(m.group(1)!),
    confident: trusted,
  );
}

// "LKR 420.00 credited to Ac No:12202XXXXX91 on 02/12/26 13:30:23
// Reason:carevan Bal:LKR 519.86 ..."
final _hnbCreditRe = RegExp(
    r'([A-Z]{3})\s*([\d,]+\.\d+)\s+(credited to|debited from)\s+Ac No:\s*'
    r'([X*\d]+)\s+on\s+(\d\d)/(\d\d)/(\d\d)\s+(\d\d):(\d\d):(\d\d)'
    r'(?:\s+Reason:\s*(.*?)\s+Bal:)?',
    dotAll: true);

SmsTransaction? _hnbCredit(String bank, String body, DateTime at) {
  final m = _hnbCreditRe.firstMatch(body);
  if (m == null) return null;
  int g(int i) => int.parse(m.group(i)!);
  final stated = _exact(2000 + g(7), g(6), g(5), g(8), g(9), g(10));
  if (stated == null) return null;
  final trusted = stated.difference(at).abs() <= _kMaxDateSkew;
  final income = m.group(3) == 'credited to';
  return SmsTransaction(
    bank: bank,
    type: income ? 'income' : 'expense',
    amount: _amount(m.group(2)!),
    currency: m.group(1)!,
    title: _title(m.group(11) ?? '', bank, income),
    date: trusted ? stated : at,
    account: _lastDigits(m.group(4)!),
    confident: trusted,
  );
}

// "Yr A/C **2435 Debited  Rs. 1,380.00: [PRCR  CARAVAN FRESH - ... LK]
// on 03-12 08:48:23"
final _panAsiaRe = RegExp(
    r'A/C\s*\*+(\d+)\s+(Debited|Credited)\s+Rs\.?\s*([\d,]+\.\d+):\s*'
    r'\[(.*?)\]\s*on\s+(\d\d)-(\d\d)\s+(\d\d):(\d\d):(\d\d)',
    dotAll: true);

SmsTransaction? _panAsia(String bank, String body, DateTime at) {
  final m = _panAsiaRe.firstMatch(body);
  if (m == null) return null;
  int g(int i) => int.parse(m.group(i)!);
  // No year in the alert: a date after the SMS arrived is last year's.
  var date = _exact(at.year, g(6), g(5), g(7), g(8), g(9));
  if (date == null || date.isAfter(at.add(_kMaxDateSkew))) {
    date = _exact(at.year - 1, g(6), g(5), g(7), g(8), g(9));
  }
  if (date == null) return null;
  final merchant = m
      .group(4)!
      .replaceFirst(RegExp(r'^[A-Z]{3,5}\s{2,}'), '') // terminal code, PRCR
      .replaceFirst(RegExp(r'\s+[A-Z]{2}$'), ''); // country, LK
  final income = m.group(2) == 'Credited';
  return SmsTransaction(
    bank: bank,
    type: income ? 'income' : 'expense',
    amount: _amount(m.group(3)!),
    currency: 'LKR',
    title: _title(merchant, bank, income),
    date: date,
    account: _lastDigits(m.group(1)!),
  );
}

// "Dear Cardholder, Purchase at NAYOMI MOBILE KIRINDIWELA LK for LKR 3,090.00
// on 29/09/26 06:29 PM has been authorised on your debit card ending #1234."
// "Withdrawal at TAJ SAMUDRA ... for LKR 100.00 on 20/08/26 11:54 AM from
// card ending #1234. Click link to view ..."
final _comBankCardRe = RegExp(
    r'\b(Purchase|Withdrawal) at (.+?) for ([A-Z]{3})\s*([\d,]+(?:\.\d+)?) on '
    r'(\d\d)/(\d\d)/(\d\d) (\d\d):(\d\d) ([AP])M '
    r'(?:has been authori[sz]ed on|from)\b.*?card ending\s*#?(\d{3,4})\b',
    dotAll: true);

SmsTransaction? _comBankCard(String bank, String body, DateTime at) {
  if (bank != 'COMBANK') return null;
  final m = _comBankCardRe.firstMatch(body);
  if (m == null) return null;
  int g(int i) => int.parse(m.group(i)!);
  if (g(8) < 1 || g(8) > 12) return null;
  final hour = g(8) % 12 + (m.group(10) == 'P' ? 12 : 0);
  final stated = _exact(2000 + g(7), g(6), g(5), hour, g(9));
  if (stated == null) return null;
  final trusted = stated.difference(at).abs() <= _kMaxDateSkew;
  // The alert ends every place with its country: "KIRINDIWELA LK".
  final place = m.group(2)!.replaceFirst(RegExp(r'\s+[A-Z]{2}$'), '');
  return SmsTransaction(
    bank: bank,
    type: 'expense',
    amount: _amount(m.group(4)!),
    currency: m.group(3)!,
    title: _title(m.group(1) == 'Withdrawal' ? 'Withdrawal at $place' : place,
        bank, false),
    date: trusted ? stated : at,
    account: m.group(11),
    card: true,
    confident: trusted,
  );
}

// "Credit for Rs. 420.00 to 8010005678 at 20:33 at DIGITAL BANKING DIVISION"
final _comBankAccountRe = RegExp(
    r'^(Credit|Debit) for Rs\.?\s*([\d,]+\.\d+) (?:to|from) ([X*\d]+) at '
    r'(\d\d):(\d\d)(?: at (.+))?$');

SmsTransaction? _comBankAccount(String bank, String body, DateTime at) {
  if (bank != 'COMBANK') return null;
  final m =
      _comBankAccountRe.firstMatch(body.replaceAll(RegExp(r'\s+'), ' ').trim());
  if (m == null) return null;
  // Only a time is stated; a late SMS after midnight means the day before.
  final h = int.parse(m.group(4)!), mi = int.parse(m.group(5)!);
  var date = _exact(at.year, at.month, at.day, h, mi);
  if (date == null) return null;
  if (date.isAfter(at.add(const Duration(minutes: 5)))) {
    date = DateTime(at.year, at.month, at.day - 1, h, mi);
  }
  final income = m.group(1) == 'Credit';
  // The bank's own channel says nothing about who paid.
  final by = m.group(6) ?? '';
  return SmsTransaction(
    bank: bank,
    type: income ? 'income' : 'expense',
    amount: _amount(m.group(2)!),
    currency: 'LKR',
    title: _title(by.startsWith('DIGITAL BANKING') ? '' : by, bank, income),
    date: date,
    account: _lastDigits(m.group(3)!),
  );
}

final _anyAmount =
    RegExp(r'(?:Rs\.?|LKR)\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false);
// Past-tense words only: "debit" or "credit" alone also appear in card
// offers, dues and loan adverts.
final _debitWord = RegExp(r'\bdebited\b|\bwithdrawn\b|\bpurchase\b|\bspent\b',
    caseSensitive: false);
final _creditWord =
    RegExp(r'\bcredited\b|\bdeposited\b|\breceived\b', caseSensitive: false);
final _notATransaction = RegExp(
    r'credit card|\bdue\b|\boffer|\blimit\b|statement|\bloan\b|reward|'
    r'cashback|\bwin\b',
    caseSensitive: false);

/// A known bank in a shape not parsed above: amount plus exactly one
/// direction word, dated when the SMS arrived.
SmsTransaction? _fallback(String bank, String body, DateTime at) {
  final amount = _anyAmount.firstMatch(body);
  if (amount == null || _notATransaction.hasMatch(body)) return null;
  final debit = _debitWord.hasMatch(body);
  final credit = _creditWord.hasMatch(body);
  if (debit == credit) return null; // neither, or both: too unsure
  return SmsTransaction(
    bank: bank,
    type: debit ? 'expense' : 'income',
    amount: _amount(amount.group(1)!),
    currency: 'LKR',
    title: _title('', bank, !debit),
    date: at,
    confident: false,
  );
}

/// A merchant or reason fit to keep: whitespace collapsed, at most 60
/// characters, and never one with a digit run of 4+ (a code or an account
/// number). Then it is the shop named in it, or else the bank's own wording.
String _title(String raw, String bank, bool income) {
  final t = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (t.isEmpty || RegExp(r'\d{4,}').hasMatch(t)) {
    // "OPENAI *CHATGPT SUBSCR +14158799686": keep the brand, not the number.
    if (shopForText(t) case final shop?) return shop.name;
    return '${kSmsBanks[bank]} ${income ? 'credit' : 'debit'}';
  }
  return t.length <= _kMaxTitleLength
      ? t
      : t.substring(0, _kMaxTitleLength).trimRight();
}
