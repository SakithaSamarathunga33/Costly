import 'package:expense_tracker/models/debt_model.dart';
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

  group('planInstallmentReminders', () {
    final now = DateTime(2026, 12, 6, 10);

    // 3 x 100.00 + the remainder: 300.01 -> 100.00, 100.00, 100.01.
    DebtModel plan(
            {double paid = 0, String id = 'plan1', double total = 300.01}) =>
        DebtModel(
          id: id,
          userId: 'local',
          name: 'Phone',
          person: 'Koko',
          totalAmount: total,
          paidAmount: paid,
          debtType: 'owed_by_me',
          createdAt: DateTime(2026, 11),
          installments: 3,
          purchaseDate: DateTime(2026, 11, 20),
        );

    test('schedules unpaid future installments and cancels only the rest', () {
      // Installment 0 due 20 Nov (past, paid), 1 due 20 Dec, 2 due 20 Jan.
      final p = planInstallmentReminders([plan(paid: 100)], now, 'Rs');
      expect(p.cancel, [installmentReminderId('plan1', 0)]);
      expect(p.schedule.map((r) => r.id), [
        installmentReminderId('plan1', 1),
        installmentReminderId('plan1', 2),
      ]);
      expect(p.schedule[0].at.millisecondsSinceEpoch,
          DateTime(2026, 12, 18, 9).millisecondsSinceEpoch);
      expect(p.schedule[0].body, 'Phone · Rs 100.00 (2 of 3)');
      expect(p.schedule.last.body, 'Phone · Rs 100.01 (3 of 3)',
          reason: 'the last one takes the remainder, to the cent');
    });

    test('an unpaid installment already past is not scheduled', () {
      final p = planInstallmentReminders([plan()], now, 'Rs');
      expect(p.cancel, [installmentReminderId('plan1', 0)],
          reason: 'its 18 Nov reminder time has gone');
      expect(p.schedule, hasLength(2));
    });

    test('ordinary debts get no reminders', () {
      final plain = DebtModel(
        id: 'd',
        userId: 'local',
        name: 'Loan',
        person: 'Sam',
        totalAmount: 50,
        debtType: 'owed_by_me',
        createdAt: DateTime(2026),
      );
      final p = planInstallmentReminders([plain], now, 'Rs');
      expect(p.cancel, isEmpty);
      expect(p.schedule, isEmpty);
    });

    test('the key is stable until a plan changes, so a re-sync can be skipped',
        () {
      final a = planInstallmentReminders([plan(paid: 100)], now, 'Rs').key;
      expect(planInstallmentReminders([plan(paid: 100)], now, 'Rs').key, a);
      expect(planInstallmentReminders([plan(paid: 200.0)], now, 'Rs').key,
          isNot(a));
      expect(
          planInstallmentReminders([plan(paid: 100)], now, r'$').key, isNot(a));
    });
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
