import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

bool _isExport(FileSystemEntity f) {
  final name = f.uri.pathSegments.last;
  return f is File &&
      ((name.startsWith('costly-statement-') && name.endsWith('.pdf')) ||
          (name.startsWith('costly-backup-') && name.endsWith('.zip')));
}

/// Removes exported statements and backup zips the app has finished handing
/// over, so every cold start leaves no copy of the user's records lying in
/// the temp folder. The documents folder is swept too for statements older
/// versions left there.
Future<void> deleteStatements() async {
  for (final get in [getTemporaryDirectory, getApplicationDocumentsDirectory]) {
    try {
      final dir = await get();
      await for (final f in dir.list()) {
        if (_isExport(f)) await f.delete();
      }
    } catch (e) {
      debugPrint('Statement cleanup: $e');
    }
  }
}
