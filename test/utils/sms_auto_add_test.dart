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

    test('account digits shorter than 3 never match', () {
      expect(
          walletForAlert(alert(account: '2435'),
              [wallet('x', bank: 'PABC', account: '5')]),
          isNull);
    });
  });

  group('canAutoAdd', () {
    final since = DateTime(2026, 12, 5, 8);

    bool can(SmsItem i, {List<TransactionModel> booked = const []}) =>
        canAutoAdd(i, since: since, homeCurrency: 'LKR', booked: booked);

    test('a confident home-currency alert after the switch qualifies', () {
      expect(can(alert()), isTrue);
    });

    test('off, older than the switch, fallback, foreign or handled: no', () {
      expect(canAutoAdd(alert(), since: null, homeCurrency: 'LKR', booked: []),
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
        amount: kAutoAddMaxAmount + 1,
        currency: 'LKR',
        title: 'Big',
        date: DateTime(2026, 12, 5, 9),
        confident: true,
      );
      expect(can(big), isFalse);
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
