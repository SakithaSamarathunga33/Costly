import 'package:expense_tracker/utils/schedule_words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 30);
  String words(String frequency, DateTime from, [DateTime? end]) =>
      scheduleInWords(frequency: frequency, from: from, end: end, now: now);

  test('a schedule with no end says so', () {
    expect(words('monthly', now), 'Every month from 30 Dec, no end date');
    expect(words('weekly', now), 'Every week from 30 Dec, no end date');
    expect(words('daily', DateTime(2027, 1, 2)),
        'Every day from 2 Jan 2027, no end date');
  });

  test('a schedule with an end names its last day', () {
    expect(words('monthly', now, DateTime(2027, 3, 30)),
        'Every month from 30 Dec until 30 Mar 2027');
  });

  test('one that has run out does not promise more payments', () {
    expect(words('monthly', DateTime(2027, 1, 30), DateTime(2026, 12, 30)),
        'No more payments after 30 Dec');
    // The end day itself still counts, whatever the time of day.
    expect(words('monthly', DateTime(2026, 12, 30, 9), DateTime(2026, 12, 30)),
        'Every month from 30 Dec until 30 Dec');
  });

  test('the end stays inside a short month', () {
    expect(monthsAfter(DateTime(2026, 11, 30), 3), DateTime(2027, 2, 28));
    expect(monthsAfter(DateTime(2026, 12, 30), 3), DateTime(2027, 3, 30));
  });
}
