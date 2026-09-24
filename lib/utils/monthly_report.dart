import 'package:intl/intl.dart';

import '../models/transaction_model.dart';

/// One-line summary of [month] for the monthly report notification, e.g.
/// "August: spent Rs 42,300, 12% less than July. Income Rs 80,000."
///
/// Null when [month] has no transactions. The comparison is left out when the
/// month before had no spending, and the income sentence when there was none.
String? monthlyReport(
    List<TransactionModel> txs, DateTime month, String currencySymbol) {
  bool inMonth(TransactionModel t, DateTime m) =>
      t.date.year == m.year && t.date.month == m.month;
  double spent(DateTime m) => txs
      .where((t) => t.type == 'expense' && inMonth(t, m))
      .fold(0.0, (s, t) => s + t.amount);

  if (!txs.any((t) => inMonth(t, month))) return null;

  final previous = DateTime(month.year, month.month - 1);
  final now = spent(month);
  final before = spent(previous);
  final income = txs
      .where((t) => t.type == 'income' && inMonth(t, month))
      .fold(0.0, (s, t) => s + t.amount);

  final money = NumberFormat('#,##0');
  String amount(double v) => '$currencySymbol ${money.format(v)}';

  final out = StringBuffer(
      '${DateFormat('MMMM').format(month)}: spent ${amount(now)}');
  if (before > 0) {
    final change = ((now - before) / before * 100).round();
    final prevName = DateFormat('MMMM').format(previous);
    out.write(change == 0
        ? ', the same as $prevName'
        : ', ${change.abs()}% ${change < 0 ? 'less' : 'more'} than $prevName');
  }
  out.write('.');
  if (income > 0) out.write(' Income ${amount(income)}.');
  return out.toString();
}
