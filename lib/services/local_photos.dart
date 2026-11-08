import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'database_service.dart';

const kReceiptsFolder = 'receipts';
const kAvatarsFolder = 'avatars';

/// The only names a photo may have, so a damaged or hand-made backup cannot
/// point outside the photo folders.
final kPhotoNamePattern =
    RegExp(r'^(receipts|avatars)/[A-Za-z0-9]+\.(jpg|jpeg|png|webp)$');

/// Receipt and profile photos, kept in the app's private folder. Records hold
/// a relative name (`receipts/abc.jpg`), never a full path, because the app's
/// folder can differ after a restore on another phone.
class LocalPhotos {
  LocalPhotos._();

  static Directory? _root;

  /// Must finish before the first photo is drawn: [fileOf] is synchronous.
  static Future<void> init() async {
    _root ??= await getApplicationSupportDirectory();
    // A restore killed part-way leaves this behind, possibly gigabytes of it.
    try {
      if (await staging.exists()) await staging.delete(recursive: true);
    } on FileSystemException catch (e) {
      debugPrint('Restore staging cleanup: $e');
    }
  }

  @visibleForTesting
  static void useRoot(Directory root) => _root = root;

  static String get _rootPath {
    final root = _root;
    if (root == null) throw StateError('LocalPhotos.init() has not run');
    return root.path;
  }

  static File fileOf(String name) => File('$_rootPath/$name');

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
    final file = fileOf(name);
    if (await file.exists()) await file.delete();
  }

  /// Every photo name currently on disk, as stored on records.
  static Future<List<String>> allNames() async {
    final names = <String>[];
    for (final folder in const [kReceiptsFolder, kAvatarsFolder]) {
      final dir = Directory('$_rootPath/$folder');
      if (!await dir.exists()) continue;
      await for (final f in dir.list()) {
        if (f is File) names.add('$folder/${f.uri.pathSegments.last}');
      }
    }
    return names;
  }

  /// Deletes the photos in [folder] whose names are not in [keep].
  static Future<void> deleteUnreferenced(
      String folder, Set<String> keep) async {
    final dir = Directory('$_rootPath/$folder');
    if (!await dir.exists()) return;
    await for (final f in dir.list()) {
      if (f is File && !keep.contains('$folder/${f.uri.pathSegments.last}')) {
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

  /// Replaces both photo folders with the ones in [source]. The old folder
  /// moves aside into [source] first, so a failed move can put it back.
  static Future<void> replaceAllFrom(Directory source) async {
    for (final folder in const [kReceiptsFolder, kAvatarsFolder]) {
      final current = Directory('$_rootPath/$folder');
      final previous = Directory('${source.path}/previous-$folder');
      final incoming = Directory('${source.path}/$folder');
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
