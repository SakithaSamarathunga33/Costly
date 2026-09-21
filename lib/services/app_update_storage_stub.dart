/// Web/unsupported stub: in-app APK downloads only exist on Android.
class ApkFile {
  ApkFile._();
  String get path =>
      throw UnsupportedError('APK download is only supported on Android.');
  void add(List<int> chunk) =>
      throw UnsupportedError('APK download is only supported on Android.');
  Future<void> close() async {}
  Future<void> discard() async {}
}

Future<ApkFile> createApkFile(String dirPath, String name) async {
  throw UnsupportedError('APK download is only supported on Android.');
}
