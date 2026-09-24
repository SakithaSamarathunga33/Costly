import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/utils/widget_figures.dart';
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
  final now = DateTime(2026, 9, 25, 10);

  test('spend is this month\'s expenses only', () {
    final f = widgetFigures([
      _tx('expense', 40000, DateTime(2026, 9, 1)),
      _tx('expense', 2300, DateTime(2026, 9, 25, 8)),
      _tx('expense', 999, DateTime(2026, 8, 31, 23, 59)),
      _tx('income', 80000, DateTime(2026, 9, 2)),
    ], now, 'Rs');
    expect(f.month, 'September');
    expect(f.spent, 'Rs 42,300');
  });

  test('balance is lifetime income minus expenses', () {
    final f = widgetFigures([
      _tx('income', 100000, DateTime(2026, 1, 5)),
      _tx('expense', 20000, DateTime(2026, 3, 5)),
      _tx('expense', 5000, DateTime(2026, 9, 5)),
    ], now, 'Rs');
    expect(f.balance, 'Rs 75,000');
  });

  test('a negative balance keeps its sign', () {
    final f = widgetFigures([_tx('expense', 1200, DateTime(2026, 9, 5))], now, '\$');
    expect(f.balance, '−\$ 1,200');
  });

  test('no transactions shows zeros', () {
    final f = widgetFigures([], now, 'Rs');
    expect(f.spent, 'Rs 0');
    expect(f.balance, 'Rs 0');
  });
}
