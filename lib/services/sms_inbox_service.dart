import 'package:flutter/foundation.dart';

import '../models/sms_item.dart';
import 'database_service.dart';

/// Pending alerts kept; past this the oldest arrivals are dropped. Anyone
/// can send an SMS under a bank's sender id, so a flood must not grow the
/// store (and every backup) without end.
const int kMaxPendingSms = 500;

/// Added and ignored alerts are forgotten this long after they arrived. A
/// first scan only looks 30 days back, so a forgotten one never returns.
const Duration kHandledSmsKeep = Duration(days: 90);

int _arrivalMs(SmsItem i) => int.tryParse(i.id.split('_')[1]) ?? 0;

/// Ids to delete: handled alerts older than [kHandledSmsKeep], and pending
/// ones past [kMaxPendingSms]. Ranked by arrival (in the id), not by the date
/// the text states, which a forged alert can set to anything.
Set<String> smsIdsToPrune(Iterable<SmsItem> items, DateTime now) {
  final cutoff = now.subtract(kHandledSmsKeep).millisecondsSinceEpoch;
  final drop = <String>{};
  final pending = <SmsItem>[];
  for (final i in items) {
    if (i.status != SmsStatus.pending) {
      if (_arrivalMs(i) < cutoff) drop.add(i.id);
    } else {
      pending.add(i);
    }
  }
  pending.sort((a, b) => _arrivalMs(b).compareTo(_arrivalMs(a)));
  for (final i in pending.skip(kMaxPendingSms)) {
    drop.add(i.id);
  }
  return drop;
}

/// Stores the "From SMS" inbox (`sms_items`).
class SmsInboxService {
  SmsInboxService({DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final LocalStore _store = localStore('sms_items');

  Future<List<SmsItem>> getAll() async => _read(await LocalDb.db);

  Future<List<SmsItem>> _read(DatabaseClient db) async {
    final records = await _store.find(db, finder: forUser(kLocalUserId));
    final items = <SmsItem>[];
    for (final r in records) {
      try {
        items.add(SmsItem.fromMap(r.value, r.key));
      } on FormatException catch (e) {
        // One bad record must not break every scan; it simply never shows.
        debugPrint('Skipping SMS item ${r.key}: $e');
      }
    }
    return items;
  }

  /// Writes the items whose id is not stored yet, in one transaction, so a
  /// rescan never brings back one the user already added or ignored. Then
  /// prunes (see [smsIdsToPrune]) in the same transaction, on every scan.
  Future<void> addNew(List<SmsItem> items) async {
    await committed((db) => db.transaction((txn) async {
          for (final item in items) {
            final ref = _store.record(item.id);
            if (await ref.exists(txn)) continue;
            await ref.put(txn, item.toMap());
          }
          final stored = await _read(txn);
          final drop = smsIdsToPrune(stored, _clock());
          if (drop.isNotEmpty) await _store.records(drop).delete(txn);
        }));
  }

  Future<void> setStatus(String id, SmsStatus status) async {
    await committed(
        (db) => _store.record(id).update(db, {'status': status.name}));
  }

  /// [setStatus] for many items in one transaction (Ignore all, its Undo).
  Future<void> setStatusMany(List<String> ids, SmsStatus status) async {
    if (ids.isEmpty) return;
    await committed((db) => db.transaction((txn) async {
          for (final id in ids) {
            await _store.record(id).update(txn, {'status': status.name});
          }
        }));
  }
}
