import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class DownloadCancelled implements Exception {
  const DownloadCancelled();
  @override
  String toString() => 'Download cancelled';
}

class DownloadFailed implements Exception {
  const DownloadFailed(this.statusCode);
  final int statusCode;
  @override
  String toString() => 'Download failed ($statusCode)';
}

class IntegrityFailed implements Exception {
  const IntegrityFailed();
  @override
  String toString() =>
      'The download does not match its published checksum. Not installing it.';
}

/// True unless [expected] (GitHub's asset `digest`, "sha256:<hex>") is present and
/// differs from [actualHex]. Old releases have no digest and pass: Android's
/// same-signer check on install still applies.
bool sha256Matches(String? expected, String actualHex) {
  if (expected == null || !expected.toLowerCase().startsWith('sha256:')) {
    return true;
  }
  return expected.substring(7).toLowerCase() == actualHex.toLowerCase();
}

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

/// Streams [url] to [write] chunk by chunk (no whole-file buffering) and reports
/// `(received, total)` after every chunk. [total] is 0 when the size is unknown.
/// [expectedTotal] (e.g. the GitHub asset size) is used when the server sends no
/// Content-Length. Throws [DownloadFailed] on a non-200 answer and
/// [DownloadCancelled] as soon as [isCancelled] returns true. When [expectedSha256]
/// is given (see [sha256Matches]) a mismatch throws [IntegrityFailed] after the last chunk.
Future<void> streamDownload({
  required http.Client client,
  required Uri url,
  required void Function(List<int> chunk) write,
  required void Function(int received, int total) onProgress,
  bool Function()? isCancelled,
  int? expectedTotal,
  String? expectedSha256,
}) async {
  final res = await client.send(http.Request('GET', url));
  if (res.statusCode != 200) throw DownloadFailed(res.statusCode);
  final total = res.contentLength ?? expectedTotal ?? 0;
  var received = 0;
  final digest = _DigestSink();
  final hasher = sha256.startChunkedConversion(digest);
  onProgress(0, total);
  await for (final chunk in res.stream) {
    if (isCancelled?.call() ?? false) throw const DownloadCancelled();
    write(chunk);
    hasher.add(chunk);
    received += chunk.length;
    onProgress(received, total);
  }
  hasher.close();
  if (!sha256Matches(expectedSha256, digest.value.toString())) {
    throw const IntegrityFailed();
  }
}
