import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/utils/monthly_report.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel _tx(String type, double amount, DateTime date) =>
    TransactionModel(
      id: '$type$amount$date',
      userId: 'u',
      title: 'x',
      amount: amount,
      type: type,
      category: 'Other',
      date: date,
    );

void main() {
  final aug = DateTime(2026, 8);

  test('compares spending with the month before', () {
    final txs = [
      _tx('expense', 40000, DateTime(2026, 8, 3)),
      _tx('expense', 2300, DateTime(2026, 8, 30, 22)),
      _tx('income', 80000, DateTime(2026, 8, 1)),
      _tx('expense', 48068.18, DateTime(2026, 7, 15)),
      _tx('expense', 999, DateTime(2026, 9, 1)), // next month, ignored
    ];
    expect(
      monthlyReport(txs, aug, 'Rs'),
      'August: spent Rs 42,300, 12% less than July. Income Rs 80,000.',
    );
  });

  test('says "more" when spending went up', () {
    final txs = [
      _tx('expense', 1500, DateTime(2026, 8, 3)),
      _tx('expense', 1000, DateTime(2026, 7, 3)),
    ];
    expect(monthlyReport(txs, aug, 'Rs'),
        'August: spent Rs 1,500, 50% more than July.');
  });

  test('leaves out the comparison when the month before is empty', () {
    final txs = [_tx('expense', 1500, DateTime(2026, 8, 3))];
    expect(monthlyReport(txs, aug, 'Rs'), 'August: spent Rs 1,500.');
  });

  test('is null for a month with no transactions', () {
    final txs = [_tx('expense', 1500, DateTime(2026, 7, 3))];
    expect(monthlyReport(txs, aug, 'Rs'), isNull);
  });

  test('January compares with December of the year before', () {
    final txs = [
      _tx('expense', 500, DateTime(2027, 1, 10)),
      _tx('expense', 1000, DateTime(2026, 12, 10)),
    ];
    expect(monthlyReport(txs, DateTime(2027, 1), 'Rs'),
        'January: spent Rs 500, 50% less than December.');
  });
}
