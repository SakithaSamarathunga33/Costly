import 'package:expense_tracker/models/sms_item.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/utils/sms_auto_add.dart';
import 'package:flutter_test/flutter_test.dart';

WalletModel wallet(String id, {String? bank, String? account}) => WalletModel(
      id: id,
      userId: 'local',
      name: id,
      bank: bank,
      account: account,
      createdAt: DateTime(2026),
    );

SmsItem alert({
  String bank = 'PABC',
  String? account = '2435',
  String currency = 'LKR',
  bool confident = true,
  bool card = false,
  DateTime? date,
  SmsStatus status = SmsStatus.pending,
}) =>
    SmsItem(
      id: 'sms_1_0000abcd',
      bank: bank,
      type: 'expense',
      amount: 1380,
      currency: currency,
      title: 'CARAVAN FRESH',
      date: date ?? DateTime(2026, 12, 5, 9),
      account: account,
      card: card,
      confident: confident,
      status: status,
    );

void main() {
  group('walletForAlert', () {
    test('a wallet linked to the same bank gets the alert', () {
      final w = walletForAlert(alert(), [
        wallet('main'),
        wallet('pabc', bank: 'PABC'),
      ]);
      expect(w?.id, 'pabc');
    });

    test('cash wallets and other banks never match', () {
      expect(
          walletForAlert(alert(), [wallet('cash'), wallet('boc', bank: 'BOC')]),
          isNull);
    });

    test('account digits pick between two accounts at one bank', () {
      final wallets = [
        wallet('salary', bank: 'PABC', account: '2435'),
        wallet('savings', bank: 'PABC', account: '9911'),
      ];
      expect(walletForAlert(alert(account: '2435'), wallets)?.id, 'salary');
      expect(walletForAlert(alert(account: '9911'), wallets)?.id, 'savings');
      expect(walletForAlert(alert(account: '7777'), wallets), isNull);
    });

    test('BOC shows 3 digits; a wallet with 4 still matches by suffix', () {
      expect(
          walletForAlert(alert(bank: 'BOC', account: '228'),
              [wallet('boc', bank: 'BOC', account: '0228')])?.id,
          'boc');
    });

    test('two unnumbered wallets at one bank are ambiguous', () {
      expect(
          walletForAlert(
              alert(), [wallet('a', bank: 'PABC'), wallet('b', bank: 'PABC')]),
          isNull);
    });

    test('an exact account match beats an unnumbered wallet', () {
      expect(
          walletForAlert(alert(account: '2435'), [
            wallet('any', bank: 'PABC'),
            wallet('exact', bank: 'PABC', account: '2435'),
          ])?.id,
          'exact');
    });
  });

  group('walletForAlert, the review fixes', () {
    test('an alert without account digits needs a bank with one wallet', () {
      expect(
          walletForAlert(alert(account: null), [
            wallet('a', bank: 'PABC'),
            wallet('b', bank: 'PABC', account: '9911'),
          ]),
          isNull);
      expect(
          walletForAlert(alert(account: null), [wallet('a', bank: 'PABC')])?.id,
          'a');
    });

    test('a card number only decides when it matches', () {
      final buy = alert(bank: 'COMBANK', account: '1234', card: true);
      final one = [wallet('com', bank: 'COMBANK', account: '5678')];
      expect(walletForAlert(buy, one)?.id, 'com',
          reason: 'the account ends 5678, its card 1234');
      final two = [...one, wallet('com2', bank: 'COMBANK', account: '9999')];
      expect(walletForAlert(buy, two), isNull, reason: 'either could own it');
      expect(
          walletForAlert(buy,
              [...two, wallet('card', bank: 'COMBANK', account: '1234')])?.id,
          'card');
      // An account number that differs is still another account.
      expect(
          walletForAlert(alert(bank: 'COMBANK', account: '1234'), one), isNull);
    });

    test('account digits shorter than 3 never match', () {
      expect(
          walletForAlert(alert(account: '2435'),
              [wallet('x', bank: 'PABC', account: '5')]),
          isNull);
    });
  });

  group('canAutoAdd', () {
    final since = DateTime(2026, 12, 5, 8);
    final now = DateTime(2026, 12, 6, 10);

    bool can(SmsItem i, {List<TransactionModel> booked = const []}) =>
        canAutoAdd(i,
            since: since,
            homeCurrency: 'LKR',
            booked: BookedIndex(booked),
            now: now);

    test('a confident home-currency alert after the switch qualifies', () {
      expect(can(alert()), isTrue);
    });

    test('off, older than the switch, fallback, foreign or handled: no', () {
      expect(
          canAutoAdd(alert(),
              since: null,
              homeCurrency: 'LKR',
              booked: BookedIndex(const []),
              now: now),
          isFalse);
      expect(can(alert(date: DateTime(2026, 12, 4))), isFalse);
      expect(can(alert(confident: false)), isFalse);
      expect(can(alert(currency: 'USD')), isFalse);
      expect(can(alert(status: SmsStatus.ignored)), isFalse);
    });

    test('amounts over the ceiling always wait for review', () {
      final big = SmsItem(
        id: 'sms_1_0000abcd',
        bank: 'PABC',
        type: 'expense',
        amount: autoAddCeiling('LKR') + 1,
        currency: 'LKR',
        title: 'Big',
        date: DateTime(2026, 12, 5, 9),
        confident: true,
      );
      expect(can(big), isFalse);
    });

    test('an alert dated in the future waits for review', () {
      // A spoofed alert stating 2099 must not be booked in 2099.
      expect(can(alert(date: DateTime(2099, 1, 1))), isFalse);
      expect(can(alert(date: now.add(const Duration(days: 2)))), isFalse);
      // Clock skew of under a day is fine.
      expect(can(alert(date: now.add(const Duration(hours: 5)))), isTrue);
    });

    test('the ceiling follows the currency', () {
      SmsItem usd(double amount) => SmsItem(
            id: 'sms_1_0000abcd',
            bank: 'HNB',
            type: 'expense',
            amount: amount,
            currency: 'USD',
            title: 'Shop',
            date: DateTime(2026, 12, 5, 9),
            confident: true,
          );
      bool canUsd(double a) => canAutoAdd(usd(a),
          since: since,
          homeCurrency: 'USD',
          booked: BookedIndex(const []),
          now: now);
      expect(canUsd(400), isTrue);
      expect(canUsd(600), isFalse, reason: '100,000 USD is not a daily buy');
      expect(autoAddCeiling('LKR'), 100000);
      expect(autoAddCeiling('INR'), lessThan(100000));
      expect(autoAddCeiling('???'), lessThanOrEqualTo(500),
          reason: 'unknown currencies get the cautious default');
    });

    test('a hand-entered transfer of the same amount counts as entered', () {
      final transfer = TransactionModel(
        id: 't',
        userId: 'local',
        title: 'To Pan Asia',
        amount: 1380,
        type: 'transfer',
        category: 'Transfer',
        date: DateTime(2026, 12, 5, 7),
      );
      expect(can(alert(), booked: [transfer]), isFalse);
    });

    test('an alert that looks already entered by hand stays for review', () {
      final manual = TransactionModel(
        id: 't',
        userId: 'local',
        title: 'Caravan',
        amount: 1380,
        type: 'expense',
        category: 'Food',
        date: DateTime(2026, 12, 5, 18),
      );
      expect(can(alert(), booked: [manual]), isFalse);
    });
  });

  group('BookedIndex', () {
    TransactionModel tx(String type, double amount, DateTime date) =>
        TransactionModel(
          id: 't',
          userId: 'local',
          title: 'x',
          amount: amount,
          type: type,
          category: 'Other',
          date: date,
        );

    test('matches type, day and cents like alreadyBooked', () {
      final item = alert();
      final day = DateTime(2026, 12, 5, 20);
      expect(BookedIndex([tx('expense', 1380, day)]).contains(item), isTrue);
      expect(
          BookedIndex([tx('expense', 1380.004, day)]).contains(item), isTrue);
      expect(BookedIndex([tx('expense', 1380.5, day)]).contains(item), isFalse);
      expect(BookedIndex([tx('income', 1380, day)]).contains(item), isFalse);
      expect(
          BookedIndex([tx('expense', 1380, DateTime(2026, 12, 6))])
              .contains(item),
          isFalse);
      expect(BookedIndex([tx('transfer', 1380, day)]).contains(item), isTrue);
      expect(BookedIndex(const []).contains(item), isFalse);
    });
  });

  group('transferMatch', () {
    final wallets = [
      WalletModel(
          id: 'main',
          userId: 'local',
          name: 'Main',
          isDefault: true,
          createdAt: DateTime(2026)),
      wallet('boc', bank: 'BOC', account: '123'),
      wallet('pabc', bank: 'PABC', account: '2435'),
    ];
    final day = DateTime(2026, 12, 5, 9);
    SmsItem leg(String id, String bank, String account, String type,
            {double amount = 5000, DateTime? date}) =>
        SmsItem(
          id: id,
          bank: bank,
          type: type,
          amount: amount,
          currency: 'LKR',
          title: bank,
          date: date ?? day,
          account: account,
          confident: true,
        );
    final out = leg('sms_1_0000000a', 'BOC', '123', 'expense');
    final into = leg('sms_2_0000000b', 'PABC', '2435', 'income');

    TransferMatch? match(SmsItem item, String wallet,
            {List<SmsItem> pending = const [],
            List<TransactionModel> booked = const []}) =>
        transferMatch(item, wallet,
            pending: pending, wallets: wallets, booked: booked);

    test('a debit and a credit in two wallets pair as one transfer', () {
      final m = match(out, 'boc', pending: [out, into])!;
      expect(m.partner, into);
      expect((m.from, m.to), ('boc', 'pabc'));
      // Seen from the credit side, the direction is the same.
      final back = match(into, 'pabc', pending: [out, into])!;
      expect((back.from, back.to), ('boc', 'pabc'));
    });

    test('the other end already booked as a row is turned into the transfer',
        () {
      final row = TransactionModel(
          id: 't1',
          userId: 'local',
          title: 'BOC',
          amount: 5000,
          type: 'expense',
          category: 'Other',
          date: day.add(const Duration(minutes: 3)));
      final m = match(into, 'pabc', booked: [row])!;
      expect(m.booked, row);
      expect((m.from, m.to), ('main', 'pabc'), reason: 'null wallet = default');
    });

    test('no pair: same wallet, same type, other amount, other day, ambiguous',
        () {
      expect(match(out, 'pabc', pending: [into]), isNull,
          reason: 'same wallet');
      expect(
          match(out, 'boc',
              pending: [leg('sms_3_0000000c', 'PABC', '2435', 'expense')]),
          isNull);
      expect(
          match(out, 'boc', pending: [
            leg('sms_3_0000000c', 'PABC', '2435', 'income', amount: 5000.5)
          ]),
          isNull);
      expect(
          match(out, 'boc', pending: [
            leg('sms_3_0000000c', 'PABC', '2435', 'income',
                date: DateTime(2026, 12, 6))
          ]),
          isNull);
      final row = TransactionModel(
          id: 't1',
          userId: 'local',
          title: 'x',
          amount: 5000,
          type: 'income',
          category: 'Other',
          date: day,
          walletId: 'main');
      expect(match(out, 'boc', pending: [into], booked: [row]), isNull,
          reason: 'two candidates: let the user decide');
    });
  });

  test('WalletModel keeps its bank link through storage and copyWith', () {
    final w = wallet('pabc', bank: 'PABC', account: '2435');
    final back = WalletModel.fromMap(w.toMap(), 'pabc');
    expect(back.bank, 'PABC');
    expect(back.account, '2435');
    final cash = back.copyWith(bank: null, account: null);
    expect(cash.bank, isNull);
    expect(cash.account, isNull);
    expect(back.copyWith(name: 'Salary').bank, 'PABC');
    // A stored bank the app no longer knows reads as no bank.
    expect(
        WalletModel.fromMap({...w.toMap(), 'bank': 'EVIL'}, 'x').bank, isNull);
  });
}
