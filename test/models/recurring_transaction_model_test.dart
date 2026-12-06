import 'package:expense_tracker/models/recurring_transaction_model.dart';
import 'package:flutter_test/flutter_test.dart';

RecurringTransactionModel _template({
  required String frequency,
  required DateTime next,
  int? anchorDay,
  DateTime? endDate,
}) =>
    RecurringTransactionModel(
      id: 'r1',
      userId: 'u1',
      title: 'Rent',
      amount: 100,
      type: 'expense',
      category: 'Housing',
      frequency: frequency,
      nextDueDate: next,
      anchorDay: anchorDay,
      endDate: endDate,
    );

void main() {
  _dstTests();
  group('nextAfter', () {
    test('daily adds one day', () {
      final r = _template(frequency: 'daily', next: DateTime(2026, 3, 1));
      expect(r.nextAfter(DateTime(2026, 3, 1)), DateTime(2026, 3, 2));
    });

    test('weekly adds seven days', () {
      final r = _template(frequency: 'weekly', next: DateTime(2026, 3, 1));
      expect(r.nextAfter(DateTime(2026, 3, 1)), DateTime(2026, 3, 8));
    });

    test('monthly on the 31st lands on the last day of February', () {
      final r = _template(frequency: 'monthly', next: DateTime(2026, 1, 31));
      expect(r.nextAfter(DateTime(2026, 1, 31)), DateTime(2026, 2, 28));
    });

    test('monthly returns to the anchor day after a short month', () {
      final r = _template(
          frequency: 'monthly', next: DateTime(2026, 2, 28), anchorDay: 31);
      expect(r.nextAfter(DateTime(2026, 2, 28)), DateTime(2026, 3, 31));
    });

    test('monthly on the 31st uses 29 February in a leap year', () {
      final r = _template(frequency: 'monthly', next: DateTime(2028, 1, 31));
      expect(r.nextAfter(DateTime(2028, 1, 31)), DateTime(2028, 2, 29));
    });

    test('monthly rolls December into January', () {
      final r = _template(frequency: 'monthly', next: DateTime(2026, 12, 15));
      expect(r.nextAfter(DateTime(2026, 12, 15)), DateTime(2027, 1, 15));
    });
  });

  group('anchorDay', () {
    test('defaults to the day of nextDueDate', () {
      final r = _template(frequency: 'monthly', next: DateTime(2026, 1, 31));
      expect(r.anchorDay, 31);
    });

    test('survives a round trip through toMap/fromMap', () {
      final r = _template(
          frequency: 'monthly', next: DateTime(2026, 2, 28), anchorDay: 31);
      final back = RecurringTransactionModel.fromMap(r.toMap(), r.id);
      expect(back.anchorDay, 31);
    });

    test('is kept by copyWith when only the due date moves', () {
      final r = _template(frequency: 'monthly', next: DateTime(2026, 1, 31));
      expect(r.copyWith(nextDueDate: DateTime(2026, 2, 28)).anchorDay, 31);
    });
  });

  group('dueDatesUntil', () {
    test('stops at the limit however old the template is', () {
      final ancient = RecurringTransactionModel(
        id: 'r',
        userId: 'u',
        title: 'x',
        amount: 1,
        type: 'expense',
        category: 'Bills',
        frequency: 'daily',
        nextDueDate: DateTime(1900, 1, 1),
      );

      final dates = ancient.dueDatesUntil(DateTime(2026, 11, 8), limit: 5);

      expect(dates, hasLength(5));
      expect(dates.first, DateTime(1900, 1, 1));
    });

    test('returns every missed month, not just one', () {
      final r = _template(frequency: 'monthly', next: DateTime(2026, 1, 5));
      expect(r.dueDatesUntil(DateTime(2026, 4, 10)), [
        DateTime(2026, 1, 5),
        DateTime(2026, 2, 5),
        DateTime(2026, 3, 5),
        DateTime(2026, 4, 5),
      ]);
    });

    test('counts a date due today', () {
      final r = _template(frequency: 'daily', next: DateTime(2026, 4, 10));
      expect(r.dueDatesUntil(DateTime(2026, 4, 10, 8, 30)),
          [DateTime(2026, 4, 10)]);
    });

    test('is empty when the next date is in the future', () {
      final r = _template(frequency: 'weekly', next: DateTime(2026, 4, 11));
      expect(r.dueDatesUntil(DateTime(2026, 4, 10, 23, 59)), isEmpty);
    });

    test('keeps month-end anchoring across the catch-up', () {
      final r = _template(frequency: 'monthly', next: DateTime(2026, 1, 31));
      expect(r.dueDatesUntil(DateTime(2026, 4, 1)), [
        DateTime(2026, 1, 31),
        DateTime(2026, 2, 28),
        DateTime(2026, 3, 31),
      ]);
    });

    test('stops at endDate, including a date due on it', () {
      final r = _template(
        frequency: 'weekly',
        next: DateTime(2026, 3, 1),
        endDate: DateTime(2026, 3, 15),
      );
      expect(r.dueDatesUntil(DateTime(2026, 5, 1)), [
        DateTime(2026, 3, 1),
        DateTime(2026, 3, 8),
        DateTime(2026, 3, 15),
      ]);
    });
  });

  test('walletId round-trips and copyWith keeps it', () {
    final r = RecurringTransactionModel(
      id: 'r',
      userId: 'u',
      title: 'Rent',
      amount: 1,
      type: 'expense',
      category: 'Housing',
      frequency: 'monthly',
      nextDueDate: DateTime(2026, 1, 5),
      walletId: 'bank',
    );
    expect(RecurringTransactionModel.fromMap(r.toMap(), 'r').walletId, 'bank');
    expect(r.copyWith(title: 'x').walletId, 'bank');
    expect(
        _template(frequency: 'daily', next: DateTime(2026, 1, 1))
            .toMap()
            .containsKey('walletId'),
        isFalse);
  });
}

void _dstTests() {
  group('calendar arithmetic', () {
    test('daily and weekly keep the clock time across any number of steps', () {
      for (final frequency in ['daily', 'weekly']) {
        final r =
            _template(frequency: frequency, next: DateTime(2026, 1, 1, 0, 0));
        var d = r.nextDueDate;
        for (var i = 0; i < 400; i++) {
          d = r.nextAfter(d);
          expect(d.hour, 0, reason: '$frequency step $i gave $d');
          expect(d.minute, 0);
        }
      }
    });

    test('daily rolls over month and year ends', () {
      final r = _template(frequency: 'daily', next: DateTime(2026, 12, 31, 9));
      expect(r.nextAfter(DateTime(2026, 12, 31, 9)), DateTime(2027, 1, 1, 9));
      expect(r.nextAfter(DateTime(2028, 2, 28)), DateTime(2028, 2, 29));
    });

    test('weekly steps seven calendar days', () {
      final r = _template(frequency: 'weekly', next: DateTime(2026, 3, 1));
      expect(r.nextAfter(DateTime(2026, 3, 28, 7, 30)),
          DateTime(2026, 4, 4, 7, 30));
    });
  });
}
