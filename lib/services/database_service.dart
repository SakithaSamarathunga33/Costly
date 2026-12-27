import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';

// Store and record methods are extensions, so every service needs these.
export 'package:sembast/sembast.dart';

/// The one person using this install. There are no accounts: every record
/// keeps a `userId` field, and it is always this.
const kLocalUserId = 'local';

/// Every store the app writes, so erase and backup cannot miss one.
const kLocalStoreNames = [
  'profile',
  'transactions',
  'recurring_transactions',
  'savings_goals',
  'debts',
  'budgets',
  'wallets',
  'custom_banks',
  'custom_categories',
  'sms_items',
];

typedef LocalStore = StoreRef<String, Map<String, Object?>>;

LocalStore localStore(String name) => stringMapStoreFactory.store(name);

Finder forUser(String userId) =>
    Finder(filter: Filter.equals('userId', userId));

/// The on-device database. All user data lives here and nowhere else.
// ponytail: dart:io only, so the real app does not run on web. Add
// sembast_web behind a conditional import if a web build ever ships.
class LocalDb {
  LocalDb._();

  static const fileName = 'costly.db';
  static Future<Database>? _open;

  static Future<Database> get db => _open ??= _openFile();

  static Future<Database> _openFile() async {
    try {
      final dir = await getApplicationSupportDirectory();
      return await databaseFactoryIo.openDatabase('${dir.path}/$fileName');
    } catch (_) {
      // Not cached, so the next read can try again.
      _open = null;
      rethrow;
    }
  }

  @visibleForTesting
  static void useDatabase(Database database) => _open = Future.value(database);
}

final _random = Random.secure();
const _idAlphabet =
    '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';

/// A random 20-character record id.
String newLocalId() => String.fromCharCodes(List.generate(
    20, (_) => _idAlphabet.codeUnitAt(_random.nextInt(_idAlphabet.length))));

/// A write that could not reach the disk, for the app root to surface.
class WriteFailure {
  WriteFailure(this.message, [DateTime? at]) : at = at ?? DateTime.now();
  final String message;
  final DateTime at;
}

/// Latest failed write. `main.dart` listens, shows a toast and refetches.
class WriteFailures {
  WriteFailures._();
  static final notifier = ValueNotifier<WriteFailure?>(null);

  static void report(Object error) {
    notifier.value = WriteFailure("A change couldn't be saved on this phone");
  }
}

/// Runs a write against the database. A failure is logged, published on
/// [WriteFailures] and rethrown, so the caller never treats it as saved.
Future<T> committed<T>(Future<T> Function(Database db) write) async {
  try {
    return await write(await LocalDb.db);
  } catch (e, stack) {
    debugPrint('Local write failed: $e\n$stack');
    WriteFailures.report(e);
    rethrow;
  }
}
