import 'package:expense_tracker/models/debt_model.dart';
import 'package:flutter_test/flutter_test.dart';

DebtModel _plan(double total, int parts, double paid) => DebtModel(
      id: 'p',
      userId: 'u',
      name: 'Shoes',
      person: 'Koko',
      totalAmount: total,
      paidAmount: paid,
      debtType: 'owed_by_me',
      createdAt: DateTime(2026, 1, 1),
      installments: parts,
      purchaseDate: DateTime(2026, 1, 1),
    );

void main() {
  test('three payments of 3999.88 count as three installments paid', () {
    final paid = 3999.88 + 3999.88 + 3999.88; // 11999.64 with float noise
    final p = _plan(15999.50, 4, paid);

    expect(p.installmentAmount, 3999.88);
    expect(p.paidInstallments, 3);
    expect(p.nextDue, DateTime(2026, 4, 1));
    expect(p.nextInstallmentAmount, closeTo(3999.86, 0.001));
  });

  test('paid installments never lag behind exact multiples', () {
    for (final total in [100.0, 99.99, 1234.57, 15999.5, 10000.0, 0.1]) {
      for (final parts in [3, 4]) {
        final part = _plan(total, parts, 0).installmentAmount;
        var paid = 0.0;
        for (var k = 1; k < parts; k++) {
          paid += part;
          expect(_plan(total, parts, paid).paidInstallments, k,
              reason: 'total $total, $parts parts, $k paid');
        }
      }
    }
  });

  test('a debt paid up to float noise is settled', () {
    final d = DebtModel(
      id: 'd',
      userId: 'u',
      name: 'Loan',
      person: 'Sam',
      totalAmount: 890.68,
      paidAmount: 218.31 + 672.3699999999999,
      debtType: 'owed_by_me',
      createdAt: DateTime(2026, 1, 1),
    );

    expect(d.isSettled, isTrue);
    expect(d.remainingAmount, 0);
  });

  test('a full cent short is still unsettled', () {
    final d = DebtModel(
      id: 'd',
      userId: 'u',
      name: 'Loan',
      person: 'Sam',
      totalAmount: 100,
      paidAmount: 99.99,
      debtType: 'owed_by_me',
      createdAt: DateTime(2026, 1, 1),
    );

    expect(d.isSettled, isFalse);
    expect(d.remainingAmount, 0.01);
  });
}
