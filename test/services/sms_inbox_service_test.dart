import 'package:expense_tracker/models/sms_item.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/sms_inbox_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

SmsItem item(int ms,
        {SmsStatus status = SmsStatus.pending, String hash = '0000abcd'}) =>
    SmsItem(
      id: 'sms_${ms}_$hash',
      bank: 'BOC',
      type: 'expense',
      amount: 100,
      currency: 'LKR',
      title: 'Shop',
      date: DateTime.fromMillisecondsSinceEpoch(ms),
      status: status,
      confident: true,
    );

void main() {
  final now = DateTime(2026, 12, 6, 12);
  int agoMs(int days) =>
      now.subtract(Duration(days: days)).millisecondsSinceEpoch;

  group('SmsItem.fromMap', () {
    final good = item(1700000000000).toMap();

    test('a field of the wrong type is a FormatException, never a TypeError',
        () {
      final bad = <String, Object?>{
        'status': 3,
        'type': 7,
        'bank': ['BOC'],
        'amount': '100',
        'currency': 840,
        'title': 12,
        'date': {'x': 1},
        'account': 1234,
        'confident': 'yes',
      };
      for (final e in bad.entries) {
        expect(
            () => SmsItem.fromMap({...good, e.key: e.value}, 'sms_1_0000abcd'),
            e.key == 'confident' ? returnsNormally : throwsFormatException,
            reason: e.key);
      }
    });
  });

  group('smsIdsToPrune', () {
    test('drops handled items after 90 days and keeps pending ones', () {
      final old = item(agoMs(91), status: SmsStatus.ignored, hash: '00000001');
      final oldAdded =
          item(agoMs(120), status: SmsStatus.added, hash: '00000002');
      final fresh =
          item(agoMs(89), status: SmsStatus.ignored, hash: '00000003');
      final oldPending = item(agoMs(200), hash: '00000004');
      expect(smsIdsToPrune([old, oldAdded, fresh, oldPending], now),
          unorderedEquals([old.id, oldAdded.id]));
    });

    test('keeps the newest $kMaxPendingSms pending, by arrival', () {
      final items = [
        for (var i = 0; i < kMaxPendingSms + 3; i++)
          item(agoMs(1) - i * 1000, hash: i.toRadixString(16).padLeft(8, '0')),
      ];
      final dropped = smsIdsToPrune(items, now);
      expect(dropped, hasLength(3));
      // The oldest arrivals go, whatever date the alert claims.
      expect(dropped, items.reversed.take(3).map((i) => i.id).toSet());
    });

    test('a spoofed future date does not outrank real arrivals', () {
      final spoof = SmsItem(
        id: 'sms_${agoMs(30)}_00000009',
        bank: 'HNB',
        type: 'expense',
        amount: 1,
        currency: 'LKR',
        title: 'Fake',
        date: DateTime(2099),
      );
      final real = [
        for (var i = 0; i < kMaxPendingSms; i++)
          item(agoMs(1) - i * 1000, hash: i.toRadixString(16).padLeft(8, '0')),
      ];
      expect(smsIdsToPrune([spoof, ...real], now), [spoof.id]);
    });
  });

  group('SmsInboxService against a database', () {
    late SmsInboxService service;

    setUp(() async {
      LocalDb.useDatabase(await databaseFactoryMemory
          .openDatabase(sembastInMemoryDatabasePath));
      service = SmsInboxService(clock: () => now);
    });

    test('addNew prunes in the same scan, even with nothing new', () async {
      final old = item(agoMs(100), status: SmsStatus.ignored, hash: '00000001');
      final keep = item(agoMs(2), hash: '00000002');
      await service.addNew([old, keep]);
      expect((await service.getAll()).map((i) => i.id), [keep.id]);

      final late = item(agoMs(95), status: SmsStatus.added, hash: '00000003');
      await service.addNew([late]);
      expect((await service.getAll()).map((i) => i.id), [keep.id]);
    });

    test('a flood of pending alerts is capped, oldest dropped', () async {
      final flood = [
        for (var i = 0; i < kMaxPendingSms + 20; i++)
          item(agoMs(1) - i * 1000, hash: i.toRadixString(16).padLeft(8, '0')),
      ];
      await service.addNew(flood);
      final left = await service.getAll();
      expect(left, hasLength(kMaxPendingSms));
      expect(left.map((i) => i.id), isNot(contains(flood.last.id)));
      expect(left.map((i) => i.id), contains(flood.first.id));
    });

    test('a record with a wrong-typed field is skipped, not fatal', () async {
      await service.addNew([item(agoMs(1))]);
      final store = localStore('sms_items');
      final db = await LocalDb.db;
      await store.record('sms_5_00000005').put(db, {
        ...item(agoMs(1), hash: '00000005').toMap(),
        'title': 12,
        'amount': 'lots',
      });
      expect(await service.getAll(), hasLength(1));
    });
  });
}
