import 'package:expense_tracker/services/notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tz.initializeTimeZones);

  test('later today when the time has not passed', () {
    final next = nextDailyReminder(DateTime(2026, 9, 25, 9, 0), 20, 0);
    expect(next.millisecondsSinceEpoch,
        DateTime(2026, 9, 25, 20, 0).millisecondsSinceEpoch);
  });

  test('tomorrow when the time has passed', () {
    final next = nextDailyReminder(DateTime(2026, 9, 25, 21, 0), 20, 0);
    expect(next.millisecondsSinceEpoch,
        DateTime(2026, 9, 26, 20, 0).millisecondsSinceEpoch);
  });

  test('the reminder is the phone\'s local time, not that hour in UTC', () {
    final now = DateTime(2026, 9, 25, 9, 0);
    final next = nextDailyReminder(now, 20, 0);
    // Same instant as 20:00 on the phone's clock, whatever its zone.
    expect(next.millisecondsSinceEpoch,
        DateTime(2026, 9, 25, 20, 0).millisecondsSinceEpoch);
  });
}
