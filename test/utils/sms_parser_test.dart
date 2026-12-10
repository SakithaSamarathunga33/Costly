import 'package:expense_tracker/utils/sms_parser.dart';
import 'package:flutter_test/flutter_test.dart';

// Real alert shapes from BOC, HNB and Pan Asia Bank, with account digits and
// balances changed.
final received = DateTime(2026, 12, 5, 7, 3);

SmsTransaction? parse(String sender, String body, [DateTime? at]) =>
    parseBankSms(sender, body, at ?? received);

void main() {
  group('BOC', () {
    test('POS/ATM transaction is an expense on the SMS time', () {
      final t = parse('BOC',
          'POS/ATM Transaction Rs 100.00 From A/C No XXXXXXXXXX123. Balance available Rs 296.93 - Thank you for banking with BOC')!;
      expect(t.bank, 'BOC');
      expect(t.type, 'expense');
      expect(t.amount, 100.0);
      expect(t.currency, 'LKR');
      expect(t.account, '123');
      expect(t.title, 'POS/ATM Transaction');
      expect(t.date, received);
    });

    test('transfer debit is an expense', () {
      final t = parse('BOC',
          'Transfer Debit Rs 10.00 From A/C No XXXXXXXXXX123. Balance available Rs 286.93 - Thank you for banking with BOC')!;
      expect(t.type, 'expense');
      expect(t.amount, 10.0);
    });

    test('online transfer credit is income, with thousands', () {
      final t = parse('BOC',
          'Online Transfer Credit Rs 12,000.50 To A/C No XXXXXXXXXX123. Balance available Rs 2286.93 - Thank you for banking with BOC')!;
      expect(t.type, 'income');
      expect(t.amount, 12000.5);
      expect(t.title, 'Online Transfer Credit');
    });
  });

  group('HNB', () {
    test('internet purchase keeps merchant, date and time', () {
      final t = parse(
          'HNB',
          'HNB SMS ALERT:INTERNET, Account:1220***1111,Location:MOBITEL (PVT) LTD, LK,Amount(Approx.):499.00 LKR,Av.Bal:20.86 LKR,Date:02.12.26,Time:14:44, Hot Line:0112462462',
          DateTime(2026, 12, 2, 14, 45))!;
      expect(t.bank, 'HNB');
      expect(t.type, 'expense');
      expect(t.amount, 499.0);
      expect(t.title, 'MOBITEL (PVT) LTD');
      expect(t.account, '1111');
      expect(t.date, DateTime(2026, 12, 2, 14, 44));
    });

    test('purchase with padded location and a foreign currency', () {
      final t = parse(
          'HNB',
          'HNB SMS ALERT: PURCHASE, Debit account:1220***1111,Location:SHAKTHI          ,\nLK,Amount(Approx.):500.00 LKR,Av.Bal:404.13 LKR,Date:28.11.26,Time:15:44, Hot Line:0112462462',
          DateTime(2026, 11, 28, 15, 45))!;
      expect(t.title, 'SHAKTHI');
      expect(t.date, DateTime(2026, 11, 28, 15, 44));

      final usd = parse(
          'HNB',
          'HNB SMS ALERT:INTERNET, Account:1220***1111,Location:upg*paymentico.com, CY,Amount(Approx.):0.89 USD,Av.Bal:95.77 LKR,Date:28.11.26,Time:23:17, Hot Line:0112462462',
          DateTime(2026, 11, 28, 23, 18))!;
      expect(usd.currency, 'USD');
      expect(usd.amount, 0.89);

      final sub = parse(
          'HNB',
          'HNB SMS ALERT:INTERNET, Account:1220***1111,Location:OPENAI *CHATGPT SUBSCR, US,Amount(Approx.):5.00 USD,Av.Bal:2000.14 LKR,Date:10.12.26,Time:15:00, Hot Line:0112462462',
          DateTime(2026, 12, 10, 15, 1))!;
      expect(sub.title, 'OPENAI *CHATGPT SUBSCR');
      expect(sub.amount, 5.0);
      expect(sub.currency, 'USD');
      expect(sub.date, DateTime(2026, 12, 10, 15));
    });

    test('credit is income with the reason as title', () {
      final t = parse(
          'HNB',
          'LKR 420.00 credited to Ac No:12202XXXXX22 on 02/12/26 13:30:23 Reason:carevan Bal:LKR 519.86 Protect from scams *DO NOT SHARE ACCOUNT DETAILS /OTP* Hotline 0112462462',
          DateTime(2026, 12, 2, 13, 31))!;
      expect(t.type, 'income');
      expect(t.amount, 420.0);
      expect(t.title, 'carevan');
      expect(t.date, DateTime(2026, 12, 2, 13, 30, 23));
    });

    const hnbAlert =
        'HNB SMS ALERT:INTERNET, Account:1220***1111,Location:MOBITEL (PVT) LTD, LK,Amount(Approx.):499.00 LKR,Av.Bal:20.86 LKR,Date:DATE,Time:14:44, Hot Line:0112462462';
    const hnbCredit =
        'LKR 420.00 credited to Ac No:12202XXXXX22 on DATE 13:30:23 Reason:carevan Bal:LKR 519.86';

    test('a body date far from the arrival time is not trusted', () {
      // A spoofed "HNB" alert dated 2099 must not be booked in 2099.
      final alert =
          parse('HNB', hnbAlert.replaceFirst('DATE', '02.12.99'), received)!;
      expect(alert.confident, isFalse);
      expect(alert.date, received);
      final credit =
          parse('HNB', hnbCredit.replaceFirst('DATE', '02/12/99'), received)!;
      expect(credit.confident, isFalse);
      expect(credit.date, received);
      // Also when it is only days off.
      final old = parse('HNB', hnbAlert.replaceFirst('DATE', '25.11.26'))!;
      expect(old.confident, isFalse);
      expect(old.date, received);
    });

    test('a body date within a day of arrival stays confident', () {
      final t = parse('HNB', hnbAlert.replaceFirst('DATE', '04.12.26'))!;
      expect(t.confident, isTrue);
      expect(t.date, DateTime(2026, 12, 4, 14, 44));
    });

    test('an impossible month or day never rolls over into another date', () {
      for (final bad in ['45.13.26', '31.02.26', '00.12.26', '02.00.26']) {
        final t = parse('HNB', hnbAlert.replaceFirst('DATE', bad));
        expect(t?.confident ?? false, isFalse, reason: bad);
        expect(t == null || t.date == received, isTrue, reason: bad);
      }
      final c = parse('HNB', hnbCredit.replaceFirst('DATE', '45/13/26'));
      expect(c?.confident ?? false, isFalse);
      expect(c == null || c.date == received, isTrue);
      final pa = parse('PABC ALERTS',
          'Yr A/C **5555 Debited  Rs. 15.00: [SHOP] on 45-13 13:12:39');
      expect(pa?.confident ?? false, isFalse);
      expect(pa == null || pa.date == received, isTrue);
    });

    test('OTP and card-added messages are ignored', () {
      expect(
          parse('HNB',
              '723412 is your OTP for transaction of LKR 499.00 on your card ending 9401. Valid for 1 minute. For support, call 0112462462.'),
          isNull);
      expect(
          parse('HNB',
              'Your Debit Card ending with ***9401 has been successfully added for Google pay. Hotline : +94112462462'),
          isNull);
    });
  });

  group('Pan Asia', () {
    test('debit keeps the merchant without its code and country', () {
      final t = parse('PABC ALERTS',
          'Yr A/C **5555 Debited  Rs. 1,380.00: [PRCR      CARAVAN FRESH - WELLAMPITWELLAMPITIYA LK] on 03-12 08:48:23\nAs of available bal :Rs. 2,330.38\n-0114667222')!;
      expect(t.bank, 'PABC');
      expect(t.type, 'expense');
      expect(t.amount, 1380.0);
      expect(t.title, 'CARAVAN FRESH - WELLAMPITWELLAMPITIYA');
      expect(t.account, '5555');
      expect(t.date, DateTime(2026, 12, 3, 8, 48, 23));
    });

    test('a December alert read in January belongs to last year', () {
      final t = parseBankSms(
          'PABC ALERTS',
          'Yr A/C **5555 Debited  Rs. 15.00: [SUCRG 02-12] on 31-12 13:12:39\nAs of available bal :Rs. 2,315.38',
          DateTime(2027, 1, 2))!;
      expect(t.date, DateTime(2026, 12, 31, 13, 12, 39));
      expect(t.title, 'SUCRG 02-12');
    });

    test('credit is income', () {
      final t = parse('PABC ALERTS',
          'Yr A/C **5555 Credited  Rs. 5,000.00: [SALARY DEC] on 04-12 17:24:47\nAs of available bal :Rs. 6,315.38')!;
      expect(t.type, 'income');
      expect(t.amount, 5000.0);
    });
  });

  group('other senders', () {
    test('a known bank in an unknown shape falls back to amount + direction',
        () {
      final t = parse('COMBANK',
          'Dear Customer, your account 8001 has been debited with LKR 2,450.00 at KEELLS SUPER.')!;
      expect(t.bank, 'COMBANK');
      expect(t.type, 'expense');
      expect(t.amount, 2450.0);
      expect(t.date, received);
    });

    test('non-bank senders and promotions are ignored', () {
      expect(parse('Dialog', 'Your bill of Rs 1,200.00 is due'), isNull);
      expect(parse('+94771234567', 'Rs 500.00 debited lol'), isNull);
      expect(
          parse('HNB', 'Get 20% off at partner stores this weekend!'), isNull);
    });

    test('zero or absurd amounts are ignored', () {
      expect(parse('COMBANK', 'Your account was debited LKR 0.00'), isNull);
    });
  });

  group('hostile or odd input (anyone can spoof a bank sender id)', () {
    test('very long bodies are refused before any regex runs', () {
      final sw = Stopwatch()..start();
      expect(parse('BOC', 'A${' ' * 20000}x'), isNull);
      expect(
          parse('HNB',
              'SMS ALERT:${'ccount:1,Location:A,LK,Amount(Approx.):1.0 LKR,' * 400}'),
          isNull);
      expect(sw.elapsedMilliseconds, lessThan(200));
    });

    test('OTP messages in other wordings are dropped', () {
      expect(parse('COMBANK', 'OTP: 482913 for your debit of LKR 1,000.00'),
          isNull);
      expect(
          parse('SAMPATH', 'Use 4829 as OTP for purchase Rs 500.00'), isNull);
      expect(parse('NSB', 'Your PIN for withdrawal of Rs 2,000.00 is 1234'),
          isNull);
    });

    test('titles never carry long digit runs and are capped', () {
      final t = parse('BOC',
          'Code 123456 for transaction Rs 100.00 From A/C No XXXXXXXXXX123.')!;
      expect(t.title, isNot(contains('123456')));
      final long = parse('BOC',
          '${'Very long merchant name ' * 10} Rs 100.00 From A/C No XX123.')!;
      expect(long.title.length, lessThanOrEqualTo(60));
    });

    test('fallback ignores credit-card dues, offers and loans', () {
      expect(
          parse('COMBANK',
              'Your Credit Card minimum payment Rs 3,000.00 is due on 10/12'),
          isNull);
      expect(
          parse('HNB', 'Credit card offer: spend Rs 5,000.00 and win'), isNull);
      expect(parse('NSB', 'Your loan of Rs 25,000.00 is ready for deposit'),
          isNull);
    });

    test('Pan Asia keeps only the last digits of a long account', () {
      final t = parse('PABC ALERTS',
          'Yr A/C **12345678 Debited  Rs. 10.00: [SHOP LK] on 03-12 08:48:23')!;
      expect(t.account, '5678');
    });
  });

  test('sender prefixes cover every bank and alias', () {
    expect(kSmsSenderPrefixes, containsAll(['BOC', 'HNB', 'PABC', 'PANASIA']));
  });

  test('isBankSender matches alphanumeric bank ids only', () {
    expect(isBankSender('BOC'), isTrue);
    expect(isBankSender('PABC ALERTS'), isTrue);
    expect(isBankSender('SAMPATH'), isTrue);
    expect(isBankSender('Dialog'), isFalse);
    expect(isBankSender('+94771234567'), isFalse);
  });
}
