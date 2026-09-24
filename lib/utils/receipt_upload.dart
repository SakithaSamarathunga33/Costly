import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// Uploads [file] with [upload] and returns its link, or null when there is
/// no file or the upload fails. Never throws: a lost receipt must not block
/// saving the transaction.
Future<String?> uploadReceiptOrNull(
    XFile? file, Future<String?> Function(XFile file) upload) async {
  if (file == null) return null;
  try {
    return await upload(file);
  } catch (e) {
    debugPrint('Receipt upload: $e');
    return null;
  }
}
