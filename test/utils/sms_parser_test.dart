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

  test('a known brand keeps its name when the alert adds a phone number', () {
    final at = DateTime(2026, 12, 27, 9, 5);
    SmsTransaction? hnb(String merchant) => parseBankSms(
        'HNB',
        'HNB SMS ALERT:INTERNET, Account:1220***4891,Location:$merchant, US,'
            'Amount(Approx.):20.00 USD,Av.Bal:100.00 LKR,Date:27.12.26,'
            'Time:09:04, Hot Line:0112462462',
        at);
    expect(hnb('OPENAI *CHATGPT SUBSCR +14158799686')?.title, 'ChatGPT');
    expect(hnb('ANTHROPIC* CLAUDE SUB')?.title, 'ANTHROPIC* CLAUDE SUB');
    // Any other merchant with a long number is still not kept.
    expect(hnb('SOME PLACE 12345678')?.title, contains('debit'));
  });

  // Real wordings (December 2026) with the card and account digits changed.
  group('Commercial Bank', () {
    SmsTransaction? at(DateTime when, String body) =>
        parseBankSms('COMBANK', body, when);

    test('a card purchase, with the shop, date and card', () {
      final t = at(
          DateTime(2026, 9, 29, 18, 30),
          'Dear Cardholder, Purchase at NAYOMI MOBILE KIRINDIWELA LK for LKR '
          '3,090.00 on 29/09/26 06:29 PM has been authorised on your debit '
          'card ending #1234.')!;
      expect(t.type, 'expense');
      expect(t.amount, 3090);
      expect(t.currency, 'LKR');
      expect(t.title, 'NAYOMI MOBILE KIRINDIWELA');
      expect(t.date, DateTime(2026, 9, 29, 18, 29));
      expect((t.account, t.card), ('1234', true));
      expect(t.confident, isTrue);
    });

    test('noon and midnight are read on the 12-hour clock', () {
      DateTime? date(String time, DateTime when) => at(
              when,
              'Dear Cardholder, Purchase at CARAVAN - SLAVE ISLAND COLOMBO 02 LK '
              'for LKR 1,340.00 on 13/08/26 $time has been authorised on your '
              'debit card ending #1234.')
          ?.date;
      expect(date('12:26 PM', DateTime(2026, 8, 13, 12, 27)),
          DateTime(2026, 8, 13, 12, 26));
      expect(date('12:05 AM', DateTime(2026, 8, 13, 0, 6)),
          DateTime(2026, 8, 13, 0, 5));
    });

    test('a purchase abroad keeps its own currency', () {
      final usd = at(
          DateTime(2026, 10, 10, 17, 51),
          'Dear Cardholder, Purchase at WWW.G2G.COM SINGAPORE SG for USD 1.14 '
          'on 10/10/26 05:51 PM has been authorised on your debit card ending '
          '#1234.')!;
      expect((usd.amount, usd.currency), (1.14, 'USD'));
      expect(usd.title, 'WWW.G2G.COM SINGAPORE');
      final idr = at(
          DateTime(2026, 8, 15, 8, 42),
          'Dear Cardholder, Purchase at Riot Games Services Pt Singapore SG '
          'for IDR 56,000.00 on 15/08/26 08:42 AM has been authorised on your '
          'debit card ending #1234.')!;
      expect((idr.amount, idr.currency), (56000, 'IDR'));
    });

    test('a Google charge with a phone number is Google', () {
      final t = at(
          DateTime(2026, 9, 8, 4, 25),
          'Dear Cardholder, Purchase at Google TwoHearts Mode 6502530000 US '
          'for LKR 1,999.00 on 08/09/26 04:24 AM has been authorised on your '
          'debit card ending #1234.');
      expect(t?.title, 'Google');
    });

    test('an ATM withdrawal', () {
      final t = at(
          DateTime(2026, 8, 20, 11, 55),
          'Withdrawal at TAJ SAMUDRA RM GALLE FACE CEGQLK for LKR 100.00 on '
          '20/08/26 11:54 AM from card ending #1234. Click link to view the '
          'Digital Receipt for Withdrawal performed at ComBank ATMs '
          'https://vas.combank.net/rec/Abc1dEfGhI2jK3')!;
      expect((t.type, t.amount), ('expense', 100));
      expect(t.title, startsWith('Withdrawal at TAJ SAMUDRA'));
      expect(t.card, isTrue);
    });

    test('money in names the account, not a card', () {
      final t = at(DateTime(2026, 9, 28, 20, 33, 40),
          'Credit for Rs. 420.00 to 8010005678 at 20:33 at DIGITAL BANKING DIVISION')!;
      expect((t.type, t.amount, t.currency), ('income', 420, 'LKR'));
      expect((t.account, t.card), ('5678', false));
      expect(t.title, 'Commercial Bank credit');
      expect(t.date, DateTime(2026, 9, 28, 20, 33));
    });

    test('a declined payment never happened', () {
      expect(
          at(
              DateTime(2026, 9, 8, 4, 25),
              'Dear Cardholder, your card was declined due to insufficient '
              'funds. The attempted transaction amount was LKR 1,999.00 at '
              'Google TwoHearts Mode 6502530000 US on 08/09/26 04:24 AM. '
              'Please check your balance and try again.'),
          isNull);
    });

    test('codes are never read', () {
      for (final body in [
        "Dear Cardholder, please verify the merchant name and transaction "
            "amount before entering the One Time Password (OTP). Keep your "
            "OTP confidential and do not share it with anyone. Your OTP at "
            "Merchant 'WWW-G2G-COM' for USD 1.14 is 100000",
        'ComBank Digital-Transfer within ComBank LKR 7,000.00 attempted. '
            'Please use code 100000 to approve. Do NOT share this number with '
            'anyone. AbcdEfGh1jk',
      ]) {
        expect(at(DateTime(2026, 10, 10, 17, 51), body), isNull);
      }
    });
  });
}
