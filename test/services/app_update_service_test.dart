import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/services/app_update_service.dart';

void main() {
  test('two-part tags parse like CI does (v2.7 -> 2.7.0)', () {
    expect(AppUpdateService.parseVersion('v2.7').toString(), '2.7.0');
    expect(AppUpdateService.parseVersion('2.7.1+5').toString(), '2.7.1');
    expect(AppUpdateService.parseVersion('v3').toString(), '3.0.0');
    expect(AppUpdateService.parseVersion('v2.7.1-beta').toString(), '2.7.1');
    expect(AppUpdateService.parseVersion('nightly'), isNull);
  });

  test('newer release compares numerically, not as text', () {
    final old = AppUpdateService.parseVersion('2.9.0')!;
    expect(AppUpdateService.parseVersion('v2.10')! > old, isTrue);
    expect(AppUpdateService.parseVersion('v2.7')! > AppUpdateService.parseVersion('2.7.0')!, isFalse);
  });
}
