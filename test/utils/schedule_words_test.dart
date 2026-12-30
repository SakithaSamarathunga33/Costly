import 'package:expense_tracker/models/recurring_transaction_model.dart';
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
        'One payment, on 30 Dec');
  });

  test('monthsAfter stays inside a short month', () {
    expect(monthsAfter(DateTime(2026, 11, 30), 3), DateTime(2027, 2, 28));
    expect(monthsAfter(DateTime(2027, 2, 28), 1, anchorDay: 31),
        DateTime(2027, 3, 31));
  });

  // What the app really books, with the end the form would save.
  List<DateTime> booked(String frequency, DateTime from, int months,
      {int? anchorDay}) {
    final end = lastPaymentWithin(
        frequency: frequency, from: from, months: months, anchorDay: anchorDay);
    final dates = RecurringTransactionModel(
      id: 'x',
      userId: 'u',
      title: 'x',
      amount: 1,
      type: 'expense',
      category: 'Food',
      frequency: frequency,
      nextDueDate: from,
      endDate: end,
      anchorDay: anchorDay,
    ).dueDatesUntil(DateTime(2040));
    expect(dates.last, end, reason: 'the end is the last payment itself');
    return dates;
  }

  test('N months books exactly N monthly payments, from any day', () {
    expect(booked('monthly', now, 3),
        [now, DateTime(2027, 1, 30), DateTime(2027, 2, 28)]);
    for (var day = 0; day < 366; day++) {
      final from = DateTime(2027, 1, 1 + day);
      for (final months in [1, 3, 6, 12]) {
        expect(booked('monthly', from, months), hasLength(months),
            reason: '$from for $months months');
      }
    }
    // Mid-way through a 31st payment, on a clamped date.
    expect(booked('monthly', DateTime(2027, 2, 28), 3, anchorDay: 31), [
      DateTime(2027, 2, 28),
      DateTime(2027, 3, 31),
      DateTime(2027, 4, 30),
    ]);
  });

  test('weekly and daily stop before the next month would start', () {
    // 30 Dec to 29 Mar: 13 Wednesdays, 90 days; 30 Mar is month four.
    expect(booked('weekly', now, 3), hasLength(13));
    expect(booked('weekly', now, 3).last, DateTime(2027, 3, 24));
    expect(booked('daily', now, 3), hasLength(90));
    expect(booked('daily', now, 3).last, DateTime(2027, 3, 29));
    // Exactly four weeks: the fifth payment belongs to the next month.
    expect(booked('weekly', DateTime(2027, 2, 1), 1), hasLength(4));
  });

  test('a saved end reads back as the months it covers', () {
    for (final f in ['daily', 'weekly', 'monthly']) {
      for (final from in [now, DateTime(2027, 1, 1), DateTime(2027, 1, 31)]) {
        for (final months in [1, 3, 6, 12]) {
          final end =
              lastPaymentWithin(frequency: f, from: from, months: months);
          expect(monthsCovering(from, end), months, reason: '$f from $from');
        }
      }
    }
    // Saved before the count was exact: 30 Mar is a fourth payment.
    expect(monthsCovering(now, DateTime(2027, 3, 30)), 4);
    expect(monthsCovering(now, DateTime(2026, 12, 1)), 0);
  });
}
