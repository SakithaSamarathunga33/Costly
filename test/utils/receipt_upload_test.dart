// test/utils/receipt_upload_test.dart
import 'dart:typed_data';
import 'package:expense_tracker/utils/receipt_upload.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  final file = XFile.fromData(Uint8List(4), name: 'r.jpg', path: 'r.jpg');

  test('no file means no upload and no link', () async {
    var calls = 0;
    expect(await uploadReceiptOrNull(null, (_) async { calls++; return 'x'; }), isNull);
    expect(calls, 0);
  });

  test('returns the uploaded link', () async {
    expect(await uploadReceiptOrNull(file, (_) async => 'https://r'), 'https://r');
  });

  test('a failed upload gives null instead of blocking the save', () async {
    expect(await uploadReceiptOrNull(file, (_) async => throw Exception('offline')), isNull);
  });
}
