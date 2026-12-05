import 'package:flutter/foundation.dart';

import '../models/sms_item.dart';
import 'database_service.dart';

/// Stores the "From SMS" inbox (`sms_items`).
class SmsInboxService {
  final LocalStore _store = localStore('sms_items');

  Future<List<SmsItem>> getAll() async {
    final records =
        await _store.find(await LocalDb.db, finder: forUser(kLocalUserId));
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
  /// rescan never brings back one the user already added or ignored.
  Future<void> addNew(List<SmsItem> items) async {
    if (items.isEmpty) return;
    await committed((db) => db.transaction((txn) async {
          for (final item in items) {
            final ref = _store.record(item.id);
            if (await ref.exists(txn)) continue;
            await ref.put(txn, item.toMap());
          }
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
