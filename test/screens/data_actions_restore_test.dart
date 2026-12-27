import 'package:expense_tracker/providers/bank_provider.dart';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/debt_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/providers/savings_goal_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/data_actions.dart';
import 'package:expense_tracker/services/app_lock_service.dart';
import 'package:expense_tracker/services/backup_service.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/local_photos.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory work;

  Future<File> backupZip() async {
    final body = utf8.encode(jsonEncode({
      'format': kBackupFormat,
      'version': kBackupVersion,
      'stores': {
        'profile': {
          kLocalUserId: {'name': 'Sam', 'currency': 'LKR'},
        },
      },
    }));
    final archive = Archive()
      ..addFile(ArchiveFile(kBackupManifestName, body.length, body));
    final file = File('${work.path}/b.zip');
    await file.writeAsBytes(ZipEncoder().encode(archive));
    return file;
  }

  setUp(() async {
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
    work = await Directory.systemTemp.createTemp('costly_restore_test');
    LocalPhotos.useRoot(await Directory('${work.path}/app').create());
  });

  tearDown(() => work.delete(recursive: true));

  group('applyRestore', () {
    test('a clean restore reports everything restored', () async {
      var reloaded = false;

      final report = await applyRestore(
        BackupService(workDir: work),
        await backupZip(),
        reload: () async => reloaded = true,
        refreshProfile: () async => true,
      );

      expect(reloaded, isTrue);
      expect(report.photosRestored, isTrue);
      expect(report.refreshFailed, isFalse);
      expect(report.message, 'Backup restored');
      expect(report.isError, isFalse);
    });

    test('a reload that throws is a soft warning, not a failed restore',
        () async {
      final report = await applyRestore(
        BackupService(workDir: work),
        await backupZip(),
        reload: () async => throw StateError('fetch'),
        refreshProfile: () async => true,
      );

      expect(report.refreshFailed, isTrue);
      expect(report.message, startsWith('Backup restored'));
      expect(report.message, contains('Restart'));
    });

    test('photos that could not move in are still reported', () async {
      final report = await applyRestore(
        BackupService(
            workDir: work, movePhotos: (_) async => throw StateError('odd')),
        await backupZip(),
        reload: () async {},
        refreshProfile: () async => true,
      );

      expect(report.photosRestored, isFalse);
      expect(report.message, 'Records restored, but the photos could not be');
      expect(report.isError, isTrue);
    });

    test('the reload runs even when the photo move threw', () async {
      var reloaded = false;

      await applyRestore(
        BackupService(
            workDir: work, movePhotos: (_) async => throw StateError('odd')),
        await backupZip(),
        reload: () async => reloaded = true,
        refreshProfile: () async => true,
      );

      expect(reloaded, isTrue);
    });

    test('a profile refresh that says no is a soft warning', () async {
      final report = await applyRestore(
        BackupService(workDir: work),
        await backupZip(),
        reload: () async {},
        refreshProfile: () async => false,
      );

      expect(report.refreshFailed, isTrue);
    });

    test('a file that is not a backup still throws and reloads nothing',
        () async {
      var reloaded = false;
      final junk = File('${work.path}/junk.zip')..writeAsBytesSync([1, 2, 3]);

      await expectLater(
        applyRestore(BackupService(workDir: work), junk,
            reload: () async => reloaded = true,
            refreshProfile: () async => true),
        throwsA(isA<BackupException>()),
      );
      expect(reloaded, isFalse);
    });
  });

  group('backupShareMessage', () {
    test('success says saved', () {
      expect(backupShareMessage(ShareResultStatus.success), 'Backup saved');
    });

    test('unavailable asks the person to check, instead of staying silent', () {
      expect(
          backupShareMessage(ShareResultStatus.unavailable), contains('Check'));
    });

    test('dismissed says nothing', () {
      expect(backupShareMessage(ShareResultStatus.dismissed), isNull);
    });
  });

  group('with App Lock on', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      AppLock.enabled.value = true;
    });
    tearDown(() => AppLock.enabled.value = false);

    Future<void> openHost(WidgetTester tester, String action) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ProfileProvider()),
          ChangeNotifierProvider(create: (_) => TransactionProvider()),
          ChangeNotifierProvider(create: (_) => CategoryProvider()),
          ChangeNotifierProvider(create: (_) => BudgetProvider()),
          ChangeNotifierProvider(create: (_) => DebtProvider()),
          ChangeNotifierProvider(create: (_) => SavingsGoalProvider()),
          ChangeNotifierProvider(create: (_) => RecurringTransactionProvider()),
          ChangeNotifierProvider(create: (_) => WalletProvider()),
          ChangeNotifierProvider(create: (_) => BankProvider()),
          ChangeNotifierProvider(
              create: (_) => SmsInboxProvider(supported: false)),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => action == 'backup'
                    ? backUpData(context)
                    : restoreData(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    Future<void> waitForText(WidgetTester tester, String text) async {
      for (var i = 0; i < 100 && find.text(text).evaluate().isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    testWidgets(
        'backing up needs the lock check, and a failed one backs up '
        'nothing', (tester) async {
      await openHost(tester, 'backup');

      await tester.tap(find.text('Choose where to save'));
      await waitForText(tester, 'Nothing was backed up');

      expect(find.text('Nothing was backed up'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('restoring needs the lock check before any file is picked',
        (tester) async {
      await openHost(tester, 'restore');

      await tester.tap(find.text('Choose backup file'));
      await waitForText(tester, 'Nothing was restored');

      expect(find.text('Nothing was restored'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
    });
  });
}
