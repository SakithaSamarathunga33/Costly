import 'dart:async';

import 'package:expense_tracker/models/sms_item.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _boc =
    'POS/ATM Transaction Rs 100.00 From A/C No XXXXXXXXXX123. Balance available Rs 296.93 - Thank you for banking with BOC';

/// An HNB credit stating [at] as its own time (a body date far from the SMS's
/// arrival is not believed, so it must follow the clock).
String _hnb(DateTime at) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'LKR 420.00 credited to Ac No:12202XXXXX22 on '
      '${two(at.day)}/${two(at.month)}/${two(at.year % 100)} '
      '${two(at.hour)}:${two(at.minute)}:${two(at.second)} '
      'Reason:carevan Bal:LKR 519.86';
}

void main() {
  late List<RawSms> inbox;
  late List<DateTime> askedSince;
  late bool permission;

  SmsInboxProvider make() => SmsInboxProvider(
        supported: true,
        reader: (since) async {
          askedSince.add(since);
          return inbox.where((m) => m.date.isAfter(since)).toList();
        },
        requestPermission: () async => permission,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
    askedSince = [];
    permission = true;
    final now = DateTime.now();
    inbox = [
      RawSms('BOC', _boc, now.subtract(const Duration(hours: 2))),
      RawSms('HNB', _hnb(now.subtract(const Duration(hours: 3))),
          now.subtract(const Duration(hours: 1))),
      RawSms('Dialog', 'Your bill is Rs 900.00', now),
      RawSms('HNB', '723412 is your OTP for LKR 499.00', now),
    ];
  });

  test('is off until enabled, and enabling needs the permission', () async {
    final p = make();
    await p.load();
    expect(p.enabled, isFalse);
    await p.scan();
    expect(askedSince, isEmpty, reason: 'never reads SMS while off');

    permission = false;
    expect(await p.enable(), isFalse);
    expect(p.enabled, isFalse);
  });

  test('first scan looks back 30 days and keeps only bank transactions',
      () async {
    final p = make();
    await p.load();
    expect(await p.enable(), isTrue);

    final lookBack = DateTime.now().difference(askedSince.single).inDays;
    expect(lookBack, 30);
    // Sorted by the transaction's own date: HNB's alert says 3 hours ago.
    expect(p.pending.map((i) => i.bank), ['BOC', 'HNB'],
        reason: 'newest first');
    expect(p.pending.last.type, 'income');
    expect(p.pending.last.title, 'carevan');
  });

  test('rescans read only newer SMS and never duplicate', () async {
    final p = make();
    await p.load();
    await p.enable();
    await p.scan();
    expect(p.pending, hasLength(2));
    expect(askedSince.last.isAfter(askedSince.first), isTrue);

    // A fresh provider (next app start) sees the same stored items.
    final again = make();
    await again.load();
    await again.scan();
    expect(again.enabled, isTrue);
    expect(again.pending, hasLength(2));
  });

  test('added and ignored items leave the inbox; ignore can be undone',
      () async {
    final p = make();
    await p.load();
    await p.enable();
    final hnb = p.pending.firstWhere((i) => i.bank == 'HNB');
    final boc = p.pending.firstWhere((i) => i.bank == 'BOC');

    await p.markAdded(hnb.id);
    await p.ignore(boc.id);
    expect(p.pending, isEmpty);

    await p.restore(boc.id);
    expect(p.pending.single.id, boc.id);
  });

  test('remembers the wallet chosen for a bank account', () async {
    final p = make();
    await p.load();
    await p.enable();
    final boc = p.pending.firstWhere((i) => i.bank == 'BOC');
    expect(await p.walletFor(boc), isNull);
    await p.rememberWallet(boc, 'w1');
    expect(await p.walletFor(boc), 'w1');
  });

  test('disabling stops reading and clear() empties the inbox', () async {
    final p = make();
    await p.load();
    await p.enable();
    await p.disable();
    final reads = askedSince.length;
    await p.scan();
    expect(askedSince.length, reads);

    await p.clear();
    expect(p.pending, isEmpty);
  });

  test('unsupported builds never read or enable', () async {
    final p = SmsInboxProvider(
      supported: false,
      reader: (_) async => fail('must not read'),
      requestPermission: () async => fail('must not ask'),
    );
    await p.load();
    expect(await p.enable(), isFalse);
  });

  test('alreadyBooked spots the same amount and type on the same day', () {
    final item = SmsItem(
      id: 'sms_1_0000abcd',
      bank: 'BOC',
      type: 'expense',
      amount: 100,
      currency: 'LKR',
      title: 'POS/ATM Transaction',
      date: DateTime(2026, 12, 5, 9),
    );
    TransactionModel tx(double amount, DateTime date, String type) =>
        TransactionModel(
          id: 't',
          userId: kLocalUserId,
          title: 'x',
          amount: amount,
          type: type,
          category: 'Food',
          date: date,
        );
    expect(alreadyBooked(item, [tx(100, DateTime(2026, 12, 5, 20), 'expense')]),
        isTrue);
    expect(alreadyBooked(item, [tx(100, DateTime(2026, 12, 6), 'expense')]),
        isFalse);
    expect(alreadyBooked(item, [tx(100, DateTime(2026, 12, 5), 'income')]),
        isFalse);
  });

  test('toDraft keeps the amount in the home currency, not in another', () {
    final item = SmsItem(
      id: 'sms_1_0000abcd',
      bank: 'HNB',
      type: 'expense',
      amount: 0.89,
      currency: 'USD',
      title: 'upg*paymentico.com',
      date: DateTime(2026, 11, 28),
    );
    final usd = item.toDraft(walletId: 'w1', homeCurrency: 'USD');
    expect(usd.amount, 0.89);
    expect(usd.notes, '');
    expect(usd.walletId, 'w1');

    final lkr = item.toDraft(homeCurrency: 'LKR');
    expect(lkr.amount, 0);
    expect(lkr.notes, 'Charged USD 0.89');

    // With the user's rate the charge is converted, to the cent.
    final converted = item.toDraft(homeCurrency: 'LKR', rate: 299.85);
    expect(converted.amount, 266.87);
    expect(converted.notes, 'Charged USD 0.89');
    expect(item.foreignCharge('LKR'), isNotNull);
    expect(item.foreignCharge('USD'), isNull);
  });

  test('a revoked permission switches reading off with a message', () async {
    final p = SmsInboxProvider(
      supported: true,
      reader: (_) async => throw PlatformException(code: 'denied'),
      requestPermission: () async => true,
    );
    await p.load();
    await p.enable();
    expect(p.enabled, isFalse);
    expect(p.error, contains('turned off'));
  });

  test('an erase during a scan drops what that scan found', () async {
    late SmsInboxProvider p;
    p = SmsInboxProvider(
      supported: true,
      reader: (since) async {
        unawaited(p.clear()); // erased while the phone was being read
        return inbox;
      },
      requestPermission: () async => true,
    );
    await p.load();
    await p.enable();
    expect(p.pending, isEmpty);
  });

  test('a future-dated SMS does not push the scan mark ahead', () async {
    inbox.add(RawSms('BOC', _boc, DateTime.now().add(const Duration(days: 3))));
    final p = make();
    await p.load();
    await p.enable();
    final mark =
        (await SharedPreferences.getInstance()).getInt('sms_scanned_until')!;
    expect(DateTime.fromMillisecondsSinceEpoch(mark).isAfter(DateTime.now()),
        isFalse);
  });

  test('the same SMS gets the same id on any phone', () {
    final at = DateTime(2026, 12, 3, 8, 48);
    expect(smsItemId('BOC', _boc, at), smsItemId('BOC', _boc, at));
    expect(smsItemId('BOC', _boc, at), isNot(smsItemId('HNB', _boc, at)));
    expect(
        smsItemId('BOC', _boc, at), matches(RegExp(r'^sms_\d+_[0-9a-f]{8}$')));
  });

  test('fromMap refuses items a hand-made backup could plant', () {
    final good = SmsItem(
      id: 'sms_1_0000abcd',
      bank: 'BOC',
      type: 'expense',
      amount: 100,
      currency: 'LKR',
      title: 'Shop',
      date: DateTime(2026, 12, 3),
    ).toMap();
    expect(SmsItem.fromMap(good, 'sms_1_0000abcd').amount, 100);
    for (final bad in <Map<String, dynamic>>[
      {...good, 'amount': 0},
      {...good, 'amount': -5},
      {...good, 'bank': 'EVIL'},
      {...good, 'title': 'x' * 61},
      {...good, 'currency': 'rupees'},
      {...good, 'account': '1234567890'},
      {...good, 'date': 'soon'},
    ]) {
      expect(
          () => SmsItem.fromMap(bad, 'sms_1_0000abcd'), throwsFormatException,
          reason: '$bad');
    }
    expect(() => SmsItem.fromMap(good, '../etc'), throwsFormatException);
  });

  test('one bad stored record is skipped, not fatal', () async {
    final db = await LocalDb.db;
    await localStore('sms_items').record('sms_1_0000abcd').put(db, {
      'userId': kLocalUserId,
      'bank': 'BOC',
      'type': 'expense',
      'amount': -1,
    });
    final p = make();
    await p.load();
    await p.enable();
    expect(p.pending.map((i) => i.bank), ['BOC', 'HNB']);
  });

  test('ignore all clears the backlog and can be undone in one go', () async {
    final p = make();
    await p.load();
    await p.enable();
    expect(p.pending, hasLength(2));

    final ids = await p.ignoreAll();
    expect(p.pending, isEmpty);
    expect(ids, hasLength(2));

    await p.restoreAll(ids);
    expect(p.pending, hasLength(2));
  });

  test('auto-add remembers when it was turned on, and forgets when off',
      () async {
    final p = make();
    await p.load();
    expect(p.autoAddSince, isNull);

    final before = DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch);
    await p.setAutoAdd(true);
    expect(p.autoAdd, isTrue);
    expect(p.autoAddSince!.isBefore(before), isFalse);

    final again = make();
    await again.load();
    expect(again.autoAddSince, p.autoAddSince, reason: 'survives a restart');

    await again.setAutoAdd(false);
    expect(again.autoAdd, isFalse);
    expect(again.autoAddSince, isNull);
  });

  test(
      'auto-add asks for notifications when turned on, and stays off if '
      'they are refused', () async {
    final p = make();
    await p.load();
    var asked = 0;

    final refused = await p.turnOnAutoAdd(askNotifications: () async {
      asked++;
      return false;
    });
    expect(refused, isFalse);
    expect(p.autoAdd, isFalse);

    final granted = await p.turnOnAutoAdd(askNotifications: () async {
      asked++;
      return true;
    });
    expect(granted, isTrue);
    expect(p.autoAdd, isTrue);
    expect(asked, 2);
  });

  test('turning reading off, or an erase, also turns auto-add off', () async {
    final p = make();
    await p.load();
    await p.enable();
    await p.setAutoAdd(true);
    await p.disable();
    expect(p.autoAdd, isFalse);

    await p.enable();
    await p.setAutoAdd(true);
    await p.clear();
    expect(p.autoAdd, isFalse);
    expect(p.loaded, isFalse, reason: 'paused until the store is reloaded');
    await p.load();
    expect(p.loaded, isTrue);
  });

  test('clear() has dropped the stored auto-add mark by the time it returns',
      () async {
    final p = make();
    await p.load();
    await p.enable();
    await p.setAutoAdd(true);
    await p.clear();
    expect(p.autoAdd, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('sms_auto_since'), isFalse,
        reason: 'else the next load() turns auto-add back on');
  });

  test('undoing an ignore moves the auto-add mark to now', () async {
    final p = make();
    await p.load();
    await p.enable();
    await p.setAutoAdd(true);
    final first = p.autoAddSince!;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final ids = await p.ignoreAll();
    await p.restoreAll(ids);
    expect(p.autoAddSince!.isAfter(first), isTrue,
        reason: 'restored alerts are older, so they wait for a tap');

    final one = p.pending.first.id;
    await p.ignore(one);
    final second = p.autoAddSince!;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await p.restore(one);
    expect(p.autoAddSince!.isAfter(second), isTrue);
  });

  test('SmsItem round-trips through its stored map', () {
    final item = SmsItem(
      id: 'sms_9_0000abcd',
      bank: 'HNB',
      type: 'expense',
      amount: 0.89,
      currency: 'USD',
      title: 'upg*paymentico.com',
      account: '1111',
      date: DateTime(2026, 11, 28, 23, 17),
      status: SmsStatus.ignored,
    );
    final back = SmsItem.fromMap(item.toMap(), 'sms_9_0000abcd');
    expect(back.toMap(), item.toMap());
    expect(back.status, SmsStatus.ignored);
    expect(() => SmsItem.fromMap({...item.toMap(), 'status': 'odd'}, 'x'),
        throwsFormatException);
  });
}
