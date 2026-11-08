import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import 'database_service.dart';
import 'local_photos.dart';
import '../models/budget_model.dart';
import '../models/debt_model.dart';
import '../models/recurring_transaction_model.dart';
import '../models/savings_goal_model.dart';
import '../models/transaction_model.dart';
import '../models/user_model.dart';
import '../models/wallet_model.dart';

const kBackupManifestName = 'costly-backup.json';
const kBackupFormat = 'costly-backup';
const kBackupVersion = 1;

/// Largest backup a restore will read, so a crafted zip cannot fill the phone.
const _kMaxBackupBytes = 2 * 1024 * 1024 * 1024;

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
  BackupService({this.workDir});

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
  /// transaction, so a bad file changes nothing.
  Future<void> restore(File file) async {
    final staging = LocalPhotos.staging;
    final input = _open(file);
    try {
      final archive = _decode(input);
      final stores = _readStores(archive);
      await _stagePhotos(archive, staging);
      await committed((db) => db.transaction((txn) async {
            for (final name in kLocalStoreNames) {
              final store = localStore(name);
              await store.drop(txn);
              for (final e in (stores[name] ?? const {}).entries) {
                await store.record(e.key).put(txn, e.value);
              }
            }
          }));
      await LocalPhotos.replaceAllFrom(staging);
    } finally {
      await input.close();
      if (await staging.exists()) await staging.delete(recursive: true);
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
      final archive = ZipDecoder().decodeStream(input);
      final total = archive.files.fold<int>(0, (sum, f) => sum + f.size);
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
        _checkPhoto(TransactionModel.fromMap(value, id).receiptUrl);
      case 'recurring_transactions':
        RecurringTransactionModel.fromMap(value, id);
      case 'savings_goals':
        SavingsGoalModel.fromMap(value, id);
      case 'debts':
        DebtModel.fromMap(value, id);
      case 'budgets':
        BudgetModel.fromMap(value, id);
      case 'wallets':
        WalletModel.fromMap(value, id);
      case 'custom_categories':
        value['name'] as String;
        value['icon'] as String;
        value['type'] as String;
        value['color'] as int;
    }
    return store == 'profile' ? value : {...value, 'userId': kLocalUserId};
  }

  void _checkPhoto(String? name) {
    if (name != null && !kPhotoNamePattern.hasMatch(name)) throw _damaged;
  }

  /// Writes only names matching [kPhotoNamePattern], so an entry like
  /// `../../costly.db` cannot land outside the staging folder.
  Future<void> _stagePhotos(Archive archive, Directory staging) async {
    if (await staging.exists()) await staging.delete(recursive: true);
    await staging.create(recursive: true);
    for (final entry in archive.files) {
      if (!entry.isFile || !kPhotoNamePattern.hasMatch(entry.name)) continue;
      final target = File('${staging.path}/${entry.name}');
      await target.parent.create(recursive: true);
      await target.writeAsBytes(entry.readBytes() ?? const []);
    }
  }
}
