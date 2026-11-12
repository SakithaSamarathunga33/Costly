import 'package:expense_tracker/models/debt_model.dart';
import 'package:flutter_test/flutter_test.dart';

DebtModel plan({double paid = 0, int parts = 3, DateTime? bought}) => DebtModel(
      id: 'p',
      userId: 'u',
      name: 'Shoes',
      person: 'Koko',
      totalAmount: 10000,
      paidAmount: paid,
      debtType: 'owed_by_me',
      createdAt: DateTime(2026, 1, 31),
      installments: parts,
      purchaseDate: bought ?? DateTime(2026, 1, 31),
    );

void main() {
  test('pay-later providers carry no brand logo (trademark policy)', () {
    expect(kPayLaterProviders.where((p) => p.containsKey('logo')), isEmpty);
  });

  test('installments split to the cent and the last one takes the remainder',
      () {
    final p = plan();
    expect(p.installmentAmount, 3333.33);
    expect(p.nextInstallmentAmount, 3333.33);
    final last = plan(paid: 6666.66);
    expect(last.paidInstallments, 2);
    expect(last.nextInstallmentAmount, closeTo(3333.34, 0.001));
  });

  test('paid count follows paid amount and settles at the total', () {
    expect(plan().paidInstallments, 0);
    expect(plan(paid: 3333.33).paidInstallments, 1);
    expect(plan(paid: 10000).paidInstallments, 3);
    expect(plan(paid: 10000).isSettled, isTrue);
    expect(plan(paid: 10000).nextDue, isNull);
  });

  test('monthly due dates keep the day and clamp to month end', () {
    final p = plan();
    expect(p.installmentDue(0), DateTime(2026, 1, 31));
    expect(p.installmentDue(1), DateTime(2026, 2, 28));
    expect(p.installmentDue(2), DateTime(2026, 3, 31));
    expect(plan(paid: 3333.33).nextDue, DateTime(2026, 2, 28));
  });

  test('ordinary debts are untouched', () {
    final d = DebtModel(
      id: 'd',
      userId: 'u',
      name: 'Loan',
      person: 'Sam',
      totalAmount: 500,
      debtType: 'owed_by_me',
      dueDate: DateTime(2026, 5, 1),
      createdAt: DateTime(2026, 1, 1),
    );
    expect(d.isPayLater, isFalse);
    expect(d.nextDue, DateTime(2026, 5, 1));
    expect(d.toMap().containsKey('installments'), isFalse);
    expect(plan().toMap()['installments'], 3);
  });
}
