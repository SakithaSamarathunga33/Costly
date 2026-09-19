import '../models/transaction_model.dart';

class DayGroup {
  DayGroup(this.day, this.items);
  final DateTime day;
  final List<TransactionModel> items;

  double get net => items.fold(0.0, (s, t) => t.type == 'income' ? s + t.amount : s - t.amount);
}

List<DayGroup> groupByDay(List<TransactionModel> sortedDescending) {
  final out = <DayGroup>[];
  for (final t in sortedDescending) {
    final d = DateTime(t.date.year, t.date.month, t.date.day);
    if (out.isNotEmpty && out.last.day == d) {
      out.last.items.add(t);
    } else {
      out.add(DayGroup(d, [t]));
    }
  }
  return out;
}
