import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kClearCachePending = 'firestore_clear_pending';

bool _isStatement(FileSystemEntity f) {
  final name = f.uri.pathSegments.last;
  return f is File &&
      name.startsWith('costly-statement-') &&
      name.endsWith('.pdf');
}

/// Removes exported statements, so a logout, erase or account deletion (and
/// every cold start) leaves no transaction list on the phone. Statements are
/// written to the temp folder; the documents folder is swept too for the ones
/// older versions left there.
Future<void> deleteStatements() async {
  for (final get in [getTemporaryDirectory, getApplicationDocumentsDirectory]) {
    try {
      final dir = await get();
      await for (final f in dir.list()) {
        if (_isStatement(f)) await f.delete();
      }
    } catch (e) {
      debugPrint('Statement cleanup: $e');
    }
  }
}

/// Asks the next start to wipe Firestore's on-device cache.
///
/// `terminate()` is not an option while the app runs: every service holds the
/// `FirebaseFirestore.instance` it was built with, and a terminated instance
/// cannot be used again. `clearPersistence()` is only allowed before
/// Firestore is first used, which is exactly the start of the next launch.
// ponytail: the cache survives until the next cold start; if that window
// matters, restart Firestore with a fresh instance behind a provider.
Future<void> markFirestoreCacheForClearing() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kClearCachePending, true);
  } catch (e) {
    debugPrint('Cache flag: $e');
  }
}

/// Runs at start-up, after `Firebase.initializeApp` and before anything reads
/// Firestore. Never throws.
Future<void> clearFirestoreCacheIfPending() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_kClearCachePending) ?? false)) return;
    await FirebaseFirestore.instance.clearPersistence();
    await prefs.remove(_kClearCachePending);
  } catch (e) {
    debugPrint('Clear Firestore cache: $e');
  }
}
