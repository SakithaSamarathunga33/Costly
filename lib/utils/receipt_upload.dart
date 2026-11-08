import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// Saves [file] with [upload] and returns its name, or null when there is
/// no file or saving fails or stalls past [timeout]. Never throws: a lost
/// receipt must not block saving the transaction.
Future<String?> uploadReceiptOrNull(
  XFile? file,
  Future<String?> Function(XFile file) upload, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  if (file == null) return null;
  try {
    return await upload(file).timeout(timeout);
  } catch (e) {
    debugPrint('Receipt save: $e');
    return null;
  }
}

/// The name an edit saves. A new photo that was stored wins; if it was not,
/// fall back to what the form still held ([kept]), so a receipt the user
/// removed before picking the failed replacement stays removed.
String? resolveReceiptUrl(
        {required bool picked,
        required String? uploaded,
        required String? kept}) =>
    picked ? uploaded ?? kept : kept;
