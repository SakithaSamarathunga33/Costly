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

/// Streams [url] to [write] chunk by chunk (no whole-file buffering) and reports
/// `(received, total)` after every chunk. [total] is 0 when the size is unknown.
/// [expectedTotal] (e.g. the GitHub asset size) is used when the server sends no
/// Content-Length. Throws [DownloadFailed] on a non-200 answer and
/// [DownloadCancelled] as soon as [isCancelled] returns true.
Future<void> streamDownload({
  required http.Client client,
  required Uri url,
  required void Function(List<int> chunk) write,
  required void Function(int received, int total) onProgress,
  bool Function()? isCancelled,
  int? expectedTotal,
}) async {
  final res = await client.send(http.Request('GET', url));
  if (res.statusCode != 200) throw DownloadFailed(res.statusCode);
  final total = res.contentLength ?? expectedTotal ?? 0;
  var received = 0;
  onProgress(0, total);
  await for (final chunk in res.stream) {
    if (isCancelled?.call() ?? false) throw const DownloadCancelled();
    write(chunk);
    received += chunk.length;
    onProgress(received, total);
  }
}
