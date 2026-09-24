import 'package:intl/intl.dart';

import '../models/transaction_model.dart';

/// What the home-screen widget shows, already formatted.
class WidgetFigures {
  const WidgetFigures(this.month, this.spent, this.balance);

  /// e.g. "September".
  final String month;

  /// This calendar month's expenses, e.g. "Rs 42,300".
  final String spent;

  /// Opening balances plus lifetime income minus expenses, signed like the
  /// app ("−Rs 1,200").
  final String balance;
}

WidgetFigures widgetFigures(
    List<TransactionModel> txs, DateTime now, String symbol,
    {double openingBalance = 0}) {
  var spent = 0.0;
  var balance = openingBalance;
  for (final t in txs) {
    balance += t.signedAmount;
    if (t.type == 'expense' &&
        t.date.year == now.year &&
        t.date.month == now.month) {
      spent += t.amount;
    }
  }
  final number = NumberFormat('#,##0');
  String money(double v) =>
      '${v < 0 ? '−' : ''}$symbol ${number.format(v.abs())}';
  return WidgetFigures(
      DateFormat('MMMM').format(now), money(spent), money(balance));
}
