import 'dart:io';

import 'package:flutter/foundation.dart';

import 'database_service.dart';
import 'local_photos.dart';
import '../models/user_model.dart';

/// The one profile on this install, kept with the rest of the data.
class ProfileService {
  final LocalStore _store = localStore('profile');

  /// Null until the setup screens have saved a profile.
  Future<UserModel?> load() async {
    final value = await _store.record(kLocalUserId).get(await LocalDb.db);
    return value == null ? null : UserModel.fromMap(value, kLocalUserId);
  }

  Future<void> save(UserModel user) async {
    await committed((db) => _store.record(kLocalUserId).put(db, user.toMap()));
  }

  /// Deletes every record, receipt photo and own picture, keeping the profile. A photo that
  /// cannot be removed now goes in the next start-up sweep, since no record
  /// points at it any more; it must not make a finished erase look failed.
  Future<void> eraseRecords() async {
    await committed((db) => db.transaction((txn) async {
          for (final name in kLocalStoreNames) {
            if (name != 'profile') await localStore(name).drop(txn);
          }
        }));
    try {
      await LocalPhotos.deleteFolder(kReceiptsFolder);
      await LocalPhotos.deleteFolder(kPicturesFolder);
    } on FileSystemException catch (e) {
      debugPrint('Erase photos: $e');
    }
  }
}
