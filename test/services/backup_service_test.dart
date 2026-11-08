import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:expense_tracker/models/user_model.dart';
import 'package:expense_tracker/services/backup_service.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/local_photos.dart';
import 'package:expense_tracker/services/profile_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

int _indexOf(List<int> haystack, List<int> needle) {
  for (var i = 0; i <= haystack.length - needle.length; i++) {
    var j = 0;
    while (j < needle.length && haystack[i + j] == needle[j]) {
      j++;
    }
    if (j == needle.length) return i;
  }
  return -1;
}

void main() {
  late Directory work;
  late BackupService backup;
  final transactions = TransactionService();
  final profile = ProfileService();

  Future<void> addExpense(String title, {String? receipt}) =>
      transactions.addTransaction(
        userId: kLocalUserId,
        title: title,
        amount: 12.5,
        type: 'expense',
        category: 'Food',
        date: DateTime(2026, 9, 1, 8, 30),
        receiptUrl: receipt,
      );

  Future<String> addPhoto(String name, List<int> bytes) async {
    final file = LocalPhotos.fileOf(name);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
    return name;
  }

  /// A backup zip with [manifest] as its record file and [extra] entries.
  Future<File> zipOf(Object? manifest,
      {Map<String, List<int>> extra = const {}}) async {
    final archive = Archive();
    final body = utf8.encode(jsonEncode(manifest));
    archive.addFile(ArchiveFile(kBackupManifestName, body.length, body));
    extra.forEach((name, bytes) {
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    });
    final file = File('${work.path}/made-by-test.zip');
    await file.writeAsBytes(ZipEncoder().encode(archive));
    return file;
  }

  Map<String, Object?> validManifest({
    Map<String, Object?> transactions = const {},
  }) =>
      {
        'format': kBackupFormat,
        'version': kBackupVersion,
        'stores': {
          'profile': {
            kLocalUserId: {'name': 'Sam', 'currency': 'LKR'},
          },
          'transactions': transactions,
        },
      };

  Map<String, Object?> row({Object? amount = 5, String? receipt}) => {
        'userId': 'someone-else',
        'title': 'Tea',
        'amount': amount,
        'type': 'expense',
        'category': 'Food',
        'date': '2026-09-01T08:30:00.000',
        'tags': <String>[],
        if (receipt != null) 'receiptUrl': receipt,
      };

  setUp(() async {
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
    work = await Directory.systemTemp.createTemp('costly_backup_test');
    LocalPhotos.useRoot(await Directory('${work.path}/app').create());
    backup = BackupService(workDir: work);
    await profile.save(UserModel(id: kLocalUserId, name: 'Me'));
  });

  tearDown(() => work.delete(recursive: true));

  test('a backup restores records, profile and photos after an erase',
      () async {
    final receipt = await addPhoto('receipts/abc123.jpg', [1, 2, 3]);
    await addExpense('Lunch', receipt: receipt);
    final file = await backup.createBackup();

    await profile.eraseRecords();
    await profile.save(UserModel(id: kLocalUserId, name: 'Changed'));
    expect(await transactions.getTransactions(kLocalUserId), isEmpty);
    expect(await LocalPhotos.fileOf(receipt).exists(), isFalse);

    await backup.restore(file);

    final row = (await transactions.getTransactions(kLocalUserId)).single;
    expect(row.title, 'Lunch');
    expect(row.date, DateTime(2026, 9, 1, 8, 30));
    expect(row.receiptUrl, receipt);
    expect(await LocalPhotos.fileOf(receipt).readAsBytes(), [1, 2, 3]);
    expect((await profile.load())?.name, 'Me');
  });

  test('names the file for the day it was made', () async {
    final file = await backup.createBackup();
    expect(file.uri.pathSegments.last,
        matches(RegExp(r'^costly-backup-\d{4}-\d{2}-\d{2}\.zip$')));
  });

  test('a restore replaces what is there rather than merging', () async {
    await addExpense('In the backup');
    final file = await backup.createBackup();
    await addExpense('Added later');
    await addPhoto('receipts/later.jpg', [9]);

    await backup.restore(file);

    expect(
        (await transactions.getTransactions(kLocalUserId)).map((t) => t.title),
        ['In the backup']);
    expect(await LocalPhotos.fileOf('receipts/later.jpg').exists(), isFalse);
  });

  test('every record comes back owned by this install', () async {
    final file = await zipOf(validManifest(transactions: {'t1': row()}));

    await backup.restore(file);

    expect((await transactions.getTransactions(kLocalUserId)).single.userId,
        kLocalUserId);
  });

  group('a bad file changes nothing', () {
    Future<void> expectRejected(File file) async {
      await addExpense('Keep me');

      await expectLater(backup.restore(file), throwsA(isA<BackupException>()));

      expect(
          (await transactions.getTransactions(kLocalUserId))
              .map((t) => t.title),
          ['Keep me']);
    }

    test('not a zip', () async {
      final file = File('${work.path}/notes.txt');
      await file.writeAsString('hello');
      await expectRejected(file);
    });

    test('a zip with no record file', () async {
      final archive = Archive()..addFile(ArchiveFile('other.txt', 1, [1]));
      final file = File('${work.path}/other.zip');
      await file.writeAsBytes(ZipEncoder().encode(archive));
      await expectRejected(file);
    });

    test('record file is not JSON', () async {
      final archive = Archive()
        ..addFile(ArchiveFile(kBackupManifestName, 1, [1]));
      final file = File('${work.path}/bad.zip');
      await file.writeAsBytes(ZipEncoder().encode(archive));
      await expectRejected(file);
    });

    test('another format', () async {
      await expectRejected(
          await zipOf({...validManifest(), 'format': 'something-else'}));
    });

    test('made by a newer version', () async {
      await expectRejected(
          await zipOf({...validManifest(), 'version': kBackupVersion + 1}));
    });

    test('an unknown store', () async {
      final manifest = validManifest();
      (manifest['stores']! as Map<String, Object?>)['surprise'] = {
        'x': <String, Object?>{},
      };
      await expectRejected(await zipOf(manifest));
    });

    test('no profile', () async {
      await expectRejected(await zipOf({
        ...validManifest(),
        'stores': {'transactions': <String, Object?>{}},
      }));
    });

    test('a record that would crash the app when read', () async {
      await expectRejected(await zipOf(
          validManifest(transactions: {'t1': row(amount: 'lots')})));
    });

    test('a date no real record could have', () async {
      final manifest = validManifest();
      (manifest['stores']! as Map<String, Object?>)['recurring_transactions'] =
          {
        'r1': {
          'title': 'Rent',
          'amount': 5,
          'type': 'expense',
          'category': 'Bills',
          'frequency': 'daily',
          'isActive': true,
          'nextDueDate': '-271821-04-20T00:00:00Z',
        },
      };
      await expectRejected(await zipOf(manifest));
    });

    test('a date that cannot be read', () async {
      await expectRejected(await zipOf(
          validManifest(transactions: {'t1': row()..['date'] = 'soon'})));
    });

    test('an amount too large to be real', () async {
      await expectRejected(
          await zipOf(validManifest(transactions: {'t1': row(amount: 1e13)})));
    });

    test('an amount too small to be real', () async {
      await expectRejected(await zipOf(
          validManifest(transactions: {'t1': row(amount: 1e-300)})));
    });

    test('a photo whose bytes were changed', () async {
      final body = utf8.encode(jsonEncode(validManifest()));
      final photo = List<int>.generate(4096, (i) => i % 251);
      final archive = Archive()
        ..addFile(ArchiveFile(kBackupManifestName, body.length, body))
        ..addFile(
            ArchiveFile.noCompress('receipts/a.jpg', photo.length, photo));
      final bytes = ZipEncoder().encode(archive);
      final at = _indexOf(bytes, photo.sublist(0, 64));
      expect(at, isNonNegative);
      bytes[at + 2000] ^= 0xFF;
      final file = File('${work.path}/flipped.zip');
      await file.writeAsBytes(bytes);

      await expectRejected(file);
    });

    test('a receipt pointing outside the photo folders', () async {
      await expectRejected(await zipOf(validManifest(
          transactions: {'t1': row(receipt: '../../costly.db')})));
    });
  });

  test('only well-named photos are written', () async {
    final file = await zipOf(validManifest(), extra: {
      'receipts/good.jpg': [7],
      '../escaped.jpg': [8],
      'receipts/../../escaped2.jpg': [8],
      'avatars/run.exe': [8],
    });

    await backup.restore(file);

    expect(await LocalPhotos.allNames(), ['receipts/good.jpg']);
    final escaped = work
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.contains('escaped'));
    expect(escaped, isEmpty);
  });

  test('a staging folder left by a killed restore is cleared at start-up',
      () async {
    await LocalPhotos.staging.create(recursive: true);

    await LocalPhotos.init();

    expect(await LocalPhotos.staging.exists(), isFalse);
  });

  test('a restore leaves no staging folder behind', () async {
    final file = await zipOf(validManifest(), extra: {
      'receipts/good.jpg': [7],
    });

    await backup.restore(file);

    final folders = Directory('${work.path}/app')
        .listSync()
        .whereType<Directory>()
        .map((d) => d.uri.pathSegments.where((s) => s.isNotEmpty).last);
    expect(folders, ['receipts']);
  });
}
