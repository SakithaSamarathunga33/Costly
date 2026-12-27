import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import 'database_service.dart';
import 'local_photos.dart';
import '../models/budget_model.dart';
import '../models/custom_bank.dart';
import '../models/debt_model.dart';
import '../models/recurring_transaction_model.dart';
import '../models/savings_goal_model.dart';
import '../models/sms_item.dart';
import '../models/transaction_model.dart';
import '../models/user_model.dart';
import '../models/wallet_model.dart';

const kBackupManifestName = 'costly-backup.json';
const kBackupFormat = 'costly-backup';

/// 2 added the user's own banks and pictures: an older app must say "update
/// first", not call the file damaged. Version 1 files still restore.
const kBackupVersion = 2;

// Limits on what a restore will read, so a crafted zip cannot exhaust the
// phone's memory or storage. Generous enough for years of real receipts.
const _kMaxBackupBytes = 1024 * 1024 * 1024;
const _kMaxManifestBytes = 16 * 1024 * 1024;
const _kMaxPhotoBytes = 25 * 1024 * 1024;
const _kMaxEntries = 100000;

// Beyond these no real record can go. Anything past them is damage, and a
// date or amount the app was never meant to handle could stop it starting.
const _kMaxAmount = 1e12;
const _kMinAmount = 1e-6;
const _kTransactionTypes = {'income', 'expense', 'transfer'};
const _kStoredDateFields = {
  'date',
  'nextDueDate',
  'endDate',
  'createdAt',
  'updatedAt',
  'deadline',
  'dueDate',
  'purchaseDate',
};

/// A backup that cannot be restored. [message] is safe to show to the user.
class BackupException implements Exception {
  const BackupException(this.message);
  final String message;

  @override
  String toString() => message;
}

const _notABackup = BackupException('This file is not a Costly backup');
const _damaged = BackupException('This backup is damaged and was not restored');
const _tooNew = BackupException(
    'This backup was made by a newer version of Costly. Update the app first');

typedef _Stores = Map<String, Map<String, Map<String, Object?>>>;

/// Writes all of the user's data to one zip, and reads it back. The zip is
/// the only way to move data to another phone or recover it after a reset.
class BackupService {
  BackupService({this.workDir, @visibleForTesting this.movePhotos});

  /// Moves the staged photos into place; [LocalPhotos.replaceAllFrom] unless a
  /// test swaps it.
  final Future<void> Function(Directory staging)? movePhotos;

  /// Where the zip is written. The system temp folder when null.
  final Directory? workDir;

  Future<File> createBackup() async {
    final db = await LocalDb.db;
    final stores = <String, Object?>{};
    for (final name in kLocalStoreNames) {
      final records = await localStore(name).find(db);
      stores[name] = {for (final r in records) r.key: r.value};
    }
    final body = utf8.encode(jsonEncode({
      'format': kBackupFormat,
      'version': kBackupVersion,
      'createdAt': DateTime.now().toIso8601String(),
      'stores': stores,
    }));

    final dir = workDir ?? await getTemporaryDirectory();
    final stamp = DateFormat('yyyy-MM-dd', 'en_US').format(DateTime.now());
    final path = '${dir.path}/costly-backup-$stamp.zip';
    final encoder = ZipFileEncoder()..create(path);
    encoder.addArchiveFile(ArchiveFile(kBackupManifestName, body.length, body));
    for (final name in await LocalPhotos.allNames()) {
      await encoder.addFile(LocalPhotos.fileOf(name), name);
    }
    await encoder.close();
    return File(path);
  }

  /// Replaces everything on this install with [file]. The whole file is
  /// checked and its photos unpacked first, and the records swap in one
  /// transaction, so a bad file changes nothing. Returns false in the one
  /// partial case: the records came back but the photos could not be moved in.
  Future<bool> restore(File file) async {
    final staging = LocalPhotos.staging;
    final input = _open(file);
    try {
      final archive = _decode(input);
      final stores = _readStores(archive);
      await _stagePhotos(archive, staging);
      await committed((db) => db.transaction((txn) async {
            // In the same transaction, so a start-up after a crash knows the
            // records changed and the staged photos must follow them in.
            await LocalPhotos.markRestorePending(txn);
            for (final name in kLocalStoreNames) {
              final store = localStore(name);
              await store.drop(txn);
              for (final e in (stores[name] ?? const {}).entries) {
                await store.record(e.key).put(txn, e.value);
              }
            }
          }));
      // The records are in. Whatever goes wrong moving the photos must not
      // turn this into a failed restore: report it as photos-only.
      try {
        await (movePhotos ?? LocalPhotos.replaceAllFrom)(staging);
        return true;
      } catch (e) {
        debugPrint('Restore photos: $e');
        return false;
      } finally {
        // A leftover marker only makes the next start re-check the photos.
        try {
          await LocalPhotos.clearRestorePending();
        } catch (e) {
          debugPrint('Restore marker: $e');
        }
      }
    } finally {
      // After the swap this must not turn a finished restore into an error.
      try {
        await input.close();
        if (await staging.exists()) await staging.delete(recursive: true);
      } on FileSystemException catch (e) {
        debugPrint('Restore cleanup: $e');
      }
    }
  }

  InputFileStream _open(File file) {
    try {
      return InputFileStream(file.path);
    } on FileSystemException {
      throw _notABackup;
    }
  }

  // The file comes from outside the app and the decoder fails in many ways on
  // bad input (including Errors), so anything it throws means "not a backup".
  Archive _decode(InputFileStream input) {
    try {
      // Entries inflate only when read, so these limits run before any of
      // that work. `verify` makes reading an entry check its CRC.
      final archive = ZipDecoder().decodeStream(input, verify: true);
      if (archive.files.length > _kMaxEntries) throw _damaged;
      var total = 0;
      for (final f in archive.files) {
        // A negative size means the entry would inflate without any limit.
        if (f.size < 0) throw _damaged;
        total += f.size;
      }
      if (total > _kMaxBackupBytes) throw _damaged;
      return archive;
    } on BackupException {
      rethrow;
    } catch (_) {
      throw _notABackup;
    }
  }

  _Stores _readStores(Archive archive) {
    final manifest = archive.findFile(kBackupManifestName);
    if (manifest == null) throw _notABackup;
    if (manifest.size > _kMaxManifestBytes) throw _damaged;
    final Object? root;
    try {
      root = jsonDecode(utf8.decode(manifest.readBytes() ?? const []));
    } catch (_) {
      throw _notABackup;
    }
    if (root is! Map<String, dynamic> || root['format'] != kBackupFormat) {
      throw _notABackup;
    }
    final version = root['version'];
    if (version is! int || version < 1) throw _notABackup;
    if (version > kBackupVersion) throw _tooNew;

    // Parsing with the real models proves the app can read every record: a
    // bad one would otherwise crash each screen that loads it, on every start.
    try {
      final stores = _parseStores(root['stores'] as Map<String, dynamic>);
      if (stores['profile']?[kLocalUserId] == null) throw _damaged;
      return stores;
    } on BackupException {
      rethrow;
    } catch (_) {
      throw _damaged;
    }
  }

  _Stores _parseStores(Map<String, dynamic> raw) {
    final stores = <String, Map<String, Map<String, Object?>>>{};
    for (final entry in raw.entries) {
      final store = entry.key;
      if (!kLocalStoreNames.contains(store)) throw _damaged;
      stores[store] = {
        for (final record in (entry.value as Map<String, dynamic>).entries)
          record.key:
              _checked(store, record.key, record.value as Map<String, dynamic>),
      };
    }
    return stores;
  }

  /// [value] ready to store, or a throw if the app could not use it.
  Map<String, Object?> _checked(
      String store, String id, Map<String, dynamic> value) {
    switch (store) {
      case 'profile':
        if (id != kLocalUserId) throw _damaged;
        _checkPhoto(UserModel.fromMap(value, id).profilePicUrl);
      case 'transactions':
        final row = TransactionModel.fromMap(value, id);
        if (!_kTransactionTypes.contains(row.type) || row.amount < 0) {
          throw _damaged;
        }
        _checkPhoto(row.receiptUrl);
      case 'recurring_transactions':
        RecurringTransactionModel.fromMap(value, id);
      case 'savings_goals':
        _checkIcon(SavingsGoalModel.fromMap(value, id).icon);
      case 'debts':
        DebtModel.fromMap(value, id);
      case 'budgets':
        BudgetModel.fromMap(value, id);
      case 'wallets':
        _checkIcon(WalletModel.fromMap(value, id).icon);
      case 'custom_banks':
        CustomBank.fromMap(value, id);
      case 'custom_categories':
        value['name'] as String;
        _checkIcon(value['icon'] as String);
        value['type'] as String;
        value['color'] as int;
      case 'sms_items':
        SmsItem.fromMap(value, id);
    }
    _checkDates(value);
    _checkNumbers(value);
    return store == 'profile' ? value : {...value, 'userId': kLocalUserId};
  }

  void _checkDates(Map<String, dynamic> value) {
    final earliest = DateTime(1900);
    final latest = DateTime(2200);
    for (final field in _kStoredDateFields) {
      final raw = value[field];
      if (raw == null) continue;
      final date = DateTime.tryParse(raw as String);
      if (date == null || date.isBefore(earliest) || date.isAfter(latest)) {
        throw _damaged;
      }
    }
  }

  void _checkNumbers(Object? value) {
    switch (value) {
      case num n:
        if (!n.isFinite || n.abs() > _kMaxAmount) throw _damaged;
        if (n != 0 && n.abs() < _kMinAmount) throw _damaged;
      case Map<String, dynamic> m:
        m.values.forEach(_checkNumbers);
      case List<dynamic> l:
        l.forEach(_checkNumbers);
    }
  }

  /// An icon is a plain key or one of the user's own pictures, never another
  /// path.
  void _checkIcon(String icon) {
    if (icon.contains('/') && !isOwnPicture(icon)) throw _damaged;
  }

  void _checkPhoto(String? name) {
    if (name != null && !kPhotoNamePattern.hasMatch(name)) throw _damaged;
  }

  /// Writes only names matching [kPhotoNamePattern], so an entry like
  /// `../../costly.db` cannot land outside the staging folder. Each photo goes
  /// straight to disk rather than through memory. A failed checksum means the
  /// file was damaged, and it is caught here, before anything has changed.
  Future<void> _stagePhotos(Archive archive, Directory staging) async {
    if (await staging.exists()) await staging.delete(recursive: true);
    // Every folder, even empty: an empty one means "no photos of that kind",
    // while a missing one means "already moved in" to crash recovery.
    for (final folder in kPhotoFolders) {
      await Directory('${staging.path}/$folder').create(recursive: true);
    }
    for (final entry in archive.files) {
      if (!entry.isFile || !kPhotoNamePattern.hasMatch(entry.name)) continue;
      final target = File('${staging.path}/${entry.name}');
      await target.parent.create(recursive: true);
      if (entry.size > _kMaxPhotoBytes) throw _damaged;
      final output = OutputFileStream(target.path);
      try {
        entry.writeContent(output);
      } on ArchiveException {
        throw _damaged;
      } finally {
        await output.close();
      }
    }
  }
}
