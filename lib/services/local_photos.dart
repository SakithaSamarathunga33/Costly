import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'database_service.dart';

const kReceiptsFolder = 'receipts';
const kAvatarsFolder = 'avatars';

/// The user's own category icons and bank logos.
const kPicturesFolder = 'pictures';

/// Every photo folder, so a backup, a restore or a sweep cannot miss one.
const kPhotoFolders = [kReceiptsFolder, kAvatarsFolder, kPicturesFolder];

/// The only names a photo may have, so a damaged or hand-made backup cannot
/// point outside the photo folders.
final kPhotoNamePattern =
    RegExp(r'^(receipts|avatars|pictures)/[A-Za-z0-9]+\.(jpg|jpeg|png|webp)$');

/// Receipt and profile photos and the user's own pictures, kept in the app's private folder. Records hold
/// a relative name (`receipts/abc.jpg`), never a full path, because the app's
/// folder can differ after a restore on another phone.
class LocalPhotos {
  LocalPhotos._();

  static Directory? _root;

  /// Must finish before the first photo is drawn: [fileOf] is synchronous.
  static Future<void> init() async {
    _root ??= await getApplicationSupportDirectory();
    await _recoverRestore();
  }

  /// A restore killed part-way leaves its staging folder behind, possibly
  /// gigabytes of it. If the records had already swapped (the marker, written
  /// in the same transaction), finish moving the photos in; otherwise the
  /// restore never happened and the staging is just deleted. When the database
  /// cannot be read the staging is kept for the next start.
  static Future<void> _recoverRestore() async {
    try {
      final pending = await hasRestorePending();
      if (pending && await staging.exists()) await replaceAllFrom(staging);
      if (pending) await clearRestorePending();
      if (await staging.exists()) await staging.delete(recursive: true);
    } catch (e) {
      debugPrint('Restore recovery: $e');
    }
  }

  static final _restoreMarker = localStore('restore_pending').record('photos');

  /// Called inside the transaction that swaps the records in, so the marker
  /// exists exactly when the records have changed.
  static Future<void> markRestorePending(DatabaseClient txn) =>
      _restoreMarker.put(txn, {'at': DateTime.now().toIso8601String()});

  static Future<bool> hasRestorePending() async =>
      await _restoreMarker.exists(await LocalDb.db);

  static Future<void> clearRestorePending() async {
    await committed((db) => _restoreMarker.delete(db));
  }

  @visibleForTesting
  static void useRoot(Directory root) => _root = root;

  static String get _rootPath {
    final root = _root;
    if (root == null) throw StateError('LocalPhotos.init() has not run');
    return root.path;
  }

  /// The file for a stored photo [name]. Throws [ArgumentError] for a name that
  /// does not match [kPhotoNamePattern], so nothing outside the photo folders
  /// can be reached through here.
  static File fileOf(String name) {
    if (!kPhotoNamePattern.hasMatch(name)) {
      throw ArgumentError.value(name, 'name', 'not a photo name');
    }
    return File('$_rootPath/$name');
  }

  /// Copies [file] into [folder] and returns the name to store on the record.
  static Future<String> save(XFile file, {required String folder}) async {
    final ext =
        file.name.contains('.') ? file.name.split('.').last.toLowerCase() : '';
    const allowed = {'jpg', 'jpeg', 'png', 'webp'};
    final name =
        '$folder/${newLocalId()}.${allowed.contains(ext) ? ext : 'jpg'}';
    await Directory('$_rootPath/$folder').create(recursive: true);
    await file.saveTo(fileOf(name).path);
    return name;
  }

  /// Removes one photo. A missing file is not an error.
  static Future<void> delete(String? name) async {
    if (name == null) return;
    if (!kPhotoNamePattern.hasMatch(name)) {
      debugPrint('Not deleting a photo with an unexpected name');
      return;
    }
    final file = fileOf(name);
    if (await file.exists()) await file.delete();
  }

  /// Every photo name currently on disk, as stored on records.
  static Future<List<String>> allNames() async {
    final names = <String>[];
    for (final folder in kPhotoFolders) {
      final dir = Directory('$_rootPath/$folder');
      if (!await dir.exists()) continue;
      await for (final f in dir.list()) {
        final name = '$folder/${f.uri.pathSegments.last}';
        if (f is File && kPhotoNamePattern.hasMatch(name)) names.add(name);
      }
    }
    return names;
  }

  /// Deletes the photos in [folder] whose names are not in [keep].
  static Future<void> deleteUnreferenced(
      String folder, Set<String> keep) async {
    if (!kPhotoFolders.contains(folder)) {
      throw ArgumentError.value(folder, 'folder', 'not a photo folder');
    }
    final dir = Directory('$_rootPath/$folder');
    if (!await dir.exists()) return;
    await for (final f in dir.list()) {
      final name = '$folder/${f.uri.pathSegments.last}';
      // Only well-named photos: anything else is not ours to remove.
      if (f is File &&
          kPhotoNamePattern.hasMatch(name) &&
          !keep.contains(name)) {
        await f.delete();
      }
    }
  }

  /// Deletes a whole photo folder.
  static Future<void> deleteFolder(String folder) async {
    final dir = Directory('$_rootPath/$folder');
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// Holds a restore's photos until its records are in. Beside the photo
  /// folders, so moving them in is a rename rather than a copy.
  static Directory get staging => Directory('$_rootPath/restore-staging');

  /// Replaces every photo folder with the one in [source]. The old folder
  /// moves aside into [source] first, so a failed move can put it back.
  /// Safe to run again over a half-finished move (crash recovery): a folder
  /// whose incoming copy is gone has already moved in and is left alone, so
  /// [source] must hold every folder, empty when the backup has no photos.
  static Future<void> replaceAllFrom(Directory source) async {
    for (final folder in kPhotoFolders) {
      final current = Directory('$_rootPath/$folder');
      final previous = Directory('${source.path}/previous-$folder');
      final incoming = Directory('${source.path}/$folder');
      if (!await incoming.exists()) continue;
      // Left by an earlier, interrupted run: those photos are already replaced.
      if (await previous.exists()) await previous.delete(recursive: true);
      if (await current.exists()) await current.rename(previous.path);
      try {
        if (await incoming.exists()) await incoming.rename(current.path);
      } on FileSystemException {
        if (await previous.exists()) await previous.rename(current.path);
        rethrow;
      }
    }
  }
}
