import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:expense_tracker/services/apk_downloader.dart';

MockClient _client({int status = 200, List<List<int>> chunks = const [], int? contentLength}) =>
    MockClient.streaming((request, _) async => http.StreamedResponse(
          Stream.fromIterable(chunks),
          status,
          contentLength: contentLength,
        ));

void main() {
  final chunks = [List.filled(400, 1), List.filled(400, 2), List.filled(200, 3)];

  test('writes every chunk in order and reports growing progress with the total', () async {
    final written = <int>[];
    final seen = <(int, int)>[];
    await streamDownload(
      client: _client(chunks: chunks, contentLength: 1000),
      url: Uri.parse('https://example.com/a.apk'),
      write: written.addAll,
      onProgress: (r, t) => seen.add((r, t)),
    );
    expect(written.length, 1000);
    expect(written.first, 1);
    expect(written.last, 3);
    expect(seen.first, (0, 1000));
    expect(seen.last, (1000, 1000));
    expect(seen.map((e) => e.$1), [0, 400, 800, 1000]);
  });

  test('falls back to the expected size when the server sends no Content-Length', () async {
    final seen = <(int, int)>[];
    await streamDownload(
      client: _client(chunks: chunks),
      url: Uri.parse('https://example.com/a.apk'),
      expectedTotal: 1000,
      write: (_) {},
      onProgress: (r, t) => seen.add((r, t)),
    );
    expect(seen.last, (1000, 1000));
  });

  test('total is 0 when the size is unknown everywhere', () async {
    final seen = <(int, int)>[];
    await streamDownload(
      client: _client(chunks: chunks),
      url: Uri.parse('https://example.com/a.apk'),
      write: (_) {},
      onProgress: (r, t) => seen.add((r, t)),
    );
    expect(seen.every((e) => e.$2 == 0), isTrue);
  });

  test('a non-200 answer throws DownloadFailed with the status code', () async {
    await expectLater(
      streamDownload(
        client: _client(status: 404),
        url: Uri.parse('https://example.com/a.apk'),
        write: (_) {},
        onProgress: (_, __) {},
      ),
      throwsA(isA<DownloadFailed>().having((e) => e.statusCode, 'statusCode', 404)),
    );
  });

  test('cancelling stops the download after the current chunk', () async {
    var cancel = false;
    final written = <int>[];
    await expectLater(
      streamDownload(
        client: _client(chunks: chunks, contentLength: 1000),
        url: Uri.parse('https://example.com/a.apk'),
        write: written.addAll,
        onProgress: (r, _) {
          if (r >= 400) cancel = true;
        },
        isCancelled: () => cancel,
      ),
      throwsA(isA<DownloadCancelled>()),
    );
    expect(written.length, 400);
  });

  group('checksum', () {
    final all = chunks.expand((c) => c).toList();
    final good = 'sha256:${sha256.convert(all)}';

    Future<void> run(String? expected) => streamDownload(
          client: _client(chunks: chunks, contentLength: 1000),
          url: Uri.parse('https://example.com/a.apk'),
          expectedSha256: expected,
          write: (_) {},
          onProgress: (_, __) {},
        );

    test('accepts the right digest (any case)', () async {
      await run(good);
      await run(good.toUpperCase().replaceFirst('SHA256', 'sha256'));
    });

    test('a wrong digest throws IntegrityFailed', () async {
      await expectLater(run('sha256:${'0' * 64}'), throwsA(isA<IntegrityFailed>()));
    });

    test('no digest published (old release) still downloads', () async {
      await run(null);
    });
  });
}
