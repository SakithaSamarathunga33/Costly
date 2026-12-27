import 'dart:async';

import 'package:expense_tracker/models/sms_item.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/user_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/profile_service.dart';
import 'package:expense_tracker/services/sms_inbox_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/services/wallet_service.dart';
import 'package:expense_tracker/widgets/sms_auto_adder.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Transactions extends TransactionService {
  final added = <TransactionModel>[];
  var attempts = 0;
  var fail = false;

  @override
  Future<List<TransactionModel>> getTransactions(String userId) async => [];

  @override
  Future<TransactionModel> addTransaction({
    required String userId,
    required String title,
    required double amount,
    required String type,
    required String category,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
    String? splitId,
    String? walletId,
    String? toWalletId,
  }) async {
    attempts++;
    if (fail) throw Exception('disk full');
    final t = TransactionModel(
      id: 't${added.length}',
      userId: userId,
      title: title,
      amount: amount,
      type: type,
      category: category,
      date: date,
      tags: tags,
      walletId: walletId,
      toWalletId: toWalletId,
    );
    added.add(t);
    return t;
  }
}

class _Wallets extends WalletService {
  _Wallets({this.withBoc = false});

  /// Adds a second linked wallet, BOC account 123.
  final bool withBoc;

  @override
  Future<List<WalletModel>> getAll(String userId) async => [
        WalletModel(
            id: 'local_main',
            userId: userId,
            name: 'Main',
            isDefault: true,
            createdAt: DateTime(2026)),
        WalletModel(
            id: 'pabc',
            userId: userId,
            name: 'Pan Asia',
            bank: 'PABC',
            createdAt: DateTime(2026)),
        if (withBoc)
          WalletModel(
              id: 'boc',
              userId: userId,
              name: 'BOC savings',
              bank: 'BOC',
              account: '123',
              createdAt: DateTime(2026)),
      ];
}

class _MemoryInbox extends SmsInboxService {
  final items = <String, SmsItem>{};
  var failStatus = false;

  @override
  Future<List<SmsItem>> getAll() async => items.values.toList();

  @override
  Future<void> addNew(List<SmsItem> found) async {
    for (final i in found) {
      items.putIfAbsent(i.id, () => i);
    }
  }

  @override
  Future<void> setStatusMany(List<String> ids, SmsStatus status) async {
    for (final id in ids) {
      await setStatus(id, status);
    }
  }

  @override
  Future<void> setStatus(String id, SmsStatus status) async {
    if (failStatus) throw Exception('disk full');
    final i = items[id]!;
    items[id] = SmsItem(
      id: i.id,
      bank: i.bank,
      type: i.type,
      amount: i.amount,
      currency: i.currency,
      title: i.title,
      date: i.date,
      account: i.account,
      confident: i.confident,
      status: status,
    );
  }
}

class _Setup {
  _Setup(this.store, this.txService, this.profile, this.inbox, this.tx,
      this.wallets);
  final _MemoryInbox store;
  final _Transactions txService;
  final ProfileProvider profile;
  final SmsInboxProvider inbox;
  final TransactionProvider tx;
  final WalletProvider wallets;
  final notified = <int>[];
  var canNotify = true;
  var permissionAsks = 0;
}

/// Two Pan Asia alerts (linked wallet) and one BOC alert (no wallet), all
/// arriving after auto-add was turned on an hour ago.
Future<_Setup> _setUp(WidgetTester tester,
    {Map<String, Object> prefs = const {},
    bool fail = false,
    bool withBoc = false,
    List<RawSms> Function(DateTime now, String dm, String hm)? sms}) async {
  final now = DateTime.now();
  final store = _MemoryInbox();
  final txService = _Transactions()..fail = fail;
  final tx = TransactionProvider(service: txService);
  final wallets = WalletProvider(service: _Wallets(withBoc: withBoc));
  late ProfileProvider profile;
  late SmsInboxProvider inbox;
  await tester.runAsync(() async {
    SharedPreferences.setMockInitialValues({
      'sms_enabled': true,
      'sms_auto_since':
          now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch,
      ...prefs,
    });
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
    await ProfileService()
        .save(UserModel(id: kLocalUserId, name: 'Me', currency: 'LKR'));
    profile = ProfileProvider();
    await profile.initialize();
    final dm =
        '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}';
    final hm =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    inbox = SmsInboxProvider(
      supported: true,
      service: store,
      requestPermission: () async => true,
      reader: (_) async =>
          sms?.call(now, dm, hm) ??
          [
            RawSms(
                'PABC ALERTS',
                'Yr A/C **2435 Debited  Rs. 1,380.00: [PRCR      CARAVAN FRESH - WELLAMPITIYA LK] on $dm $hm:00',
                now),
            RawSms(
                'PABC ALERTS',
                'Yr A/C **2435 Debited  Rs. 250.00: [PRCR      PHARMACY LK] on $dm $hm:30',
                now.add(const Duration(seconds: 30))),
            RawSms(
                'BOC',
                'POS/ATM Transaction Rs 100.00 From A/C No XXXXXXXXXX123.',
                now),
          ],
    );
    await inbox.load();
    await inbox.scan();
    await tx.fetchTransactions(kLocalUserId);
    await wallets.fetch(kLocalUserId);
  });
  return _Setup(store, txService, profile, inbox, tx, wallets);
}

Future<void> _pumpAdder(WidgetTester tester, _Setup s) async {
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: s.profile),
      ChangeNotifierProvider.value(value: s.tx),
      ChangeNotifierProvider.value(value: s.wallets),
      ChangeNotifierProvider.value(value: s.inbox),
    ],
    child: SmsAutoAdder(
      notify: (n) async => s.notified.add(n),
      canNotify: () async {
        s.permissionAsks++;
        return s.canNotify;
      },
      child: const SizedBox(),
    ),
  ));
  // SharedPreferences round trips need real async between pumps.
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

void main() {
  testWidgets(
      'books linked bank alerts into their wallet, tags them, notifies once',
      (tester) async {
    final s = await _setUp(tester);
    await _pumpAdder(tester, s);

    expect(
        s.txService.added.map((t) => t.amount), unorderedEquals([1380, 250]));
    for (final t in s.txService.added) {
      expect(t.walletId, 'pabc');
      expect(t.tags, [kSmsAutoTag]);
      expect(t.type, 'expense');
    }
    expect(s.inbox.pending.single.bank, 'BOC', reason: 'no wallet linked');
    expect(s.notified, [2]);
  });

  // Moving money from Pan Asia to BOC sends two alerts: a debit and a
  // credit. Both are the user's own wallets, so it is one transfer.
  testWidgets('a debit and a credit between linked wallets book one transfer',
      (tester) async {
    final s = await _setUp(tester,
        withBoc: true,
        sms: (now, dm, hm) => [
              RawSms(
                  'PABC ALERTS',
                  'Yr A/C **2435 Debited  Rs. 5,000.00: [CEFT TRANSFER LK] on $dm $hm:00',
                  now),
              RawSms(
                  'BOC',
                  'Online Transfer Credit Rs 5,000.00 To A/C No XXXXXXXXXX123. Balance available Rs 7286.93',
                  now.add(const Duration(minutes: 1))),
            ]);
    await _pumpAdder(tester, s);

    final t = s.txService.added.single;
    expect(t.type, 'transfer', reason: 'not an expense plus an income');
    expect(t.amount, 5000);
    expect(t.walletId, 'pabc');
    expect(t.toWalletId, 'boc');
    expect(t.tags, [kSmsAutoTag]);
    expect(s.inbox.pending, isEmpty, reason: 'both alerts cleared');
  });

  testWidgets('a failed write stops the pass instead of retrying in a loop',
      (tester) async {
    final s = await _setUp(tester, fail: true);
    await _pumpAdder(tester, s);

    expect(s.txService.attempts, 1);
    expect(s.inbox.pending, hasLength(3), reason: 'nothing marked added');
    expect(s.notified, isEmpty);
  });

  testWidgets('a failed mark still announces what was booked', (tester) async {
    final s = await _setUp(tester);
    s.store.failStatus = true;
    await _pumpAdder(tester, s);

    expect(s.txService.added, isNotEmpty);
    expect(s.notified, [s.txService.added.length],
        reason: 'booked rows must never go unannounced');
  });

  testWidgets('without notification permission nothing is booked silently',
      (tester) async {
    final s = await _setUp(tester);
    s.canNotify = false;
    await _pumpAdder(tester, s);

    expect(s.permissionAsks, greaterThan(0));
    expect(s.txService.attempts, 0);
    expect(s.inbox.pending, hasLength(3), reason: 'left for a tap');
    expect(s.notified, isEmpty);
  });

  testWidgets('the daily cap holds the rest for review', (tester) async {
    final today = DateUtils.dateOnly(DateTime.now()).toIso8601String();
    final s = await _setUp(tester, prefs: {
      'sms_auto_day': today,
      'sms_auto_count': kAutoAddDailyCap - 1,
    });
    await _pumpAdder(tester, s);

    expect(s.txService.added, hasLength(1));
    expect(s.inbox.pending, hasLength(2));
  });

  testWidgets('nothing is booked while the inbox is paused for a reload',
      (tester) async {
    final s = await _setUp(tester);
    unawaited(s.inbox.clear()); // as an erase or restore does first
    await _pumpAdder(tester, s);
    expect(s.txService.attempts, 0);
  });
}
