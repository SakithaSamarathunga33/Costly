import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Where share_plus copies a file before handing it to the share sheet.
const _kShareCacheFolder = 'share_plus';

bool _isExport(FileSystemEntity f) {
  final name = f.uri.pathSegments.last;
  return f is File &&
      ((name.startsWith('costly-statement-') && name.endsWith('.pdf')) ||
          (name.startsWith('costly-backup-') && name.endsWith('.zip')));
}

/// Removes exported statements and backup zips the app has finished handing
/// over, so every cold start (and every erase) leaves no copy of the user's
/// records lying in the temp folder. That includes the private copies the
/// share sheet and the file picker make of a backup. The documents folder is
/// swept too for statements older versions left there. Never throws.
Future<void> deleteStatements() async {
  try {
    await FilePicker.clearTemporaryFiles();
    final shareCopies = Directory(
        '${(await getTemporaryDirectory()).path}/$_kShareCacheFolder');
    if (await shareCopies.exists()) await shareCopies.delete(recursive: true);
  } catch (e) {
    // No plugin in tests; a leftover is retried on the next cold start.
    debugPrint('Export cache cleanup: $e');
  }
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
