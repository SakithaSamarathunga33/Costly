import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/utils/format_bytes.dart';

void main() {
  test('formats bytes, KB and MB like a file manager (binary units)', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(900), '900 B');
    expect(formatBytes(2048), '2 KB');
    expect(formatBytes(66583099), '63.5 MB'); // the v2.11.0 universal APK
    expect(formatBytes(1024 * 1024), '1.0 MB');
    expect(formatBytes(250 * 1024 * 1024), '250 MB');
  });
}
