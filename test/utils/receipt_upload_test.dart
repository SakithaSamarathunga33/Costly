import 'dart:async';
// test/utils/receipt_upload_test.dart
import 'dart:typed_data';
import 'package:expense_tracker/utils/receipt_upload.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  final file = XFile.fromData(Uint8List(4), name: 'r.jpg', path: 'r.jpg');

  test('no file means no upload and no link', () async {
    var calls = 0;
    expect(
        await uploadReceiptOrNull(null, (_) async {
          calls++;
          return 'x';
        }),
        isNull);
    expect(calls, 0);
  });

  test('returns the uploaded link', () async {
    expect(
        await uploadReceiptOrNull(file, (_) async => 'https://r'), 'https://r');
  });

  test('a failed upload gives null instead of blocking the save', () async {
    expect(
        await uploadReceiptOrNull(
            file, (_) async => throw Exception('offline')),
        isNull);
  });

  test('a stalled upload gives up instead of holding the save', () async {
    final never = Completer<String?>();
    expect(
      await uploadReceiptOrNull(file, (_) => never.future,
          timeout: const Duration(milliseconds: 20)),
      isNull,
    );
  });

  group('resolveReceiptUrl', () {
    test('a new upload wins', () {
      expect(
          resolveReceiptUrl(
              picked: true, uploaded: 'https://new', kept: 'https://old'),
          'https://new');
    });

    test('a failed replacement keeps the link the user still had', () {
      expect(
          resolveReceiptUrl(picked: true, uploaded: null, kept: 'https://old'),
          'https://old');
    });

    test('a removed receipt stays removed when the replacement fails', () {
      expect(
          resolveReceiptUrl(picked: true, uploaded: null, kept: null), isNull);
    });

    test('no new photo keeps whatever the form kept', () {
      expect(
          resolveReceiptUrl(picked: false, uploaded: null, kept: 'https://old'),
          'https://old');
      expect(
          resolveReceiptUrl(picked: false, uploaded: null, kept: null), isNull);
    });
  });
}
