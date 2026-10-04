import 'package:expense_tracker/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz;

void main() {
  setUpAll(tz.initializeTimeZones);

  test('reminder fires at 09:00 local two days before the due date', () {
    final at = installmentReminderTime(DateTime(2026, 3, 1));
    expect(at.millisecondsSinceEpoch,
        DateTime(2026, 2, 27, 9).millisecondsSinceEpoch);
  });

  test('ids are stable, distinct per installment and clear of 1-3', () {
    expect(installmentReminderId('abc', 0), installmentReminderId('abc', 0));
    expect(installmentReminderId('abc', 0),
        isNot(installmentReminderId('abc', 1)));
    expect(installmentReminderId('abc', 0),
        isNot(installmentReminderId('abd', 0)));
    expect(installmentReminderId('abc', 3), greaterThanOrEqualTo(1000));
    expect(installmentReminderId('zzz', 15), lessThan(1 << 31));
  });

  test('a plan owns a block of ids: no installment of one plan hits another',
      () {
    final ids = <int>{};
    var count = 0;
    for (final debt in ['a1', 'b2', 'c3', 'plan-xyz', 'zzz']) {
      for (var i = 0; i < kMaxReminderInstallments; i++) {
        ids.add(installmentReminderId(debt, i));
        count++;
      }
    }
    expect(ids.length, count);
    // Installment 16 used to land on the next block's first id.
    expect(
        installmentReminderId('abc', 16), installmentReminderId('abc', 0) + 16);
  });
}
