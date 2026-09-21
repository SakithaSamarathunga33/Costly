import 'dart:io';

/// APK file being written chunk by chunk during an in-app update.
class ApkFile {
  ApkFile._(this.path, this._sink);

  final String path;
  final IOSink _sink;

  void add(List<int> chunk) => _sink.add(chunk);

  Future<void> close() async {
    await _sink.flush();
    await _sink.close();
  }

  /// Close and delete a partial download.
  Future<void> discard() async {
    try {
      await _sink.close();
    } catch (_) {}
    try {
      await File(path).delete();
    } catch (_) {}
  }
}

Future<ApkFile> createApkFile(String dirPath, String name) async {
  final safe = name.replaceAll(RegExp(r'[/\\]'), '_');
  final file = File('$dirPath/$safe');
  return ApkFile._(file.path, file.openWrite());
}
