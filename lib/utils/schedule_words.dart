import 'package:intl/intl.dart';

/// "Every month from 30 Dec, no end date", or "… until 30 Mar 2027". The year
/// shows only when it is not this one.
String scheduleInWords({
  required String frequency,
  required DateTime from,
  DateTime? end,
  DateTime? now,
}) {
  final year = (now ?? DateTime.now()).year;
  String date(DateTime d) =>
      DateFormat(d.year == year ? 'd MMM' : 'd MMM yyyy').format(d);
  if (end != null) {
    // The end day still counts, whatever the time on [from].
    final last = DateTime(end.year, end.month, end.day);
    final first = DateTime(from.year, from.month, from.day);
    if (last.isBefore(first)) return 'No more payments after ${date(end)}';
    if (last == first) return 'One payment, on ${date(end)}';
  }
  final unit = switch (frequency) {
    'daily' => 'day',
    'weekly' => 'week',
    _ => 'month',
  };
  return 'Every $unit from ${date(from)}'
      '${end == null ? ', no end date' : ' until ${date(end)}'}';
}

/// The same day [months] later, held to the end of a shorter month. A monthly
/// payment passes its [anchorDay], so one on the 31st that is now on 28 Feb
/// goes back to 31 Mar.
DateTime monthsAfter(DateTime from, int months, {int? anchorDay}) {
  final day = anchorDay ?? from.day;
  final lastDay = DateTime(from.year, from.month + months + 1, 0).day;
  return DateTime(
      from.year, from.month + months, day < lastDay ? day : lastDay);
}

/// The last payment of a schedule that runs for [months] months from [from].
/// The day the next month would start is not in it, so 3 months of a monthly
/// payment is three payments, not four. Saved as the end date.
DateTime lastPaymentWithin({
  required String frequency,
  required DateTime from,
  required int months,
  int? anchorDay,
}) {
  if (frequency != 'daily' && frequency != 'weekly') {
    return monthsAfter(from, months - 1, anchorDay: anchorDay);
  }
  final next = monthsAfter(from, months);
  // UTC, so a clock change does not make a day short.
  final days = DateTime.utc(next.year, next.month, next.day)
      .difference(DateTime.utc(from.year, from.month, from.day))
      .inDays;
  final step = frequency == 'weekly' ? 7 : 1;
  return DateTime(from.year, from.month, from.day + (days - 1) ~/ step * step);
}

/// How many months from [from] it takes to include [end]; 0 once it has passed.
int monthsCovering(DateTime from, DateTime end, {int? anchorDay}) {
  final last = DateTime(end.year, end.month, end.day);
  if (last.isBefore(DateTime(from.year, from.month, from.day))) return 0;
  final months = (end.year - from.year) * 12 + end.month - from.month;
  return monthsAfter(from, months, anchorDay: anchorDay).isAfter(last)
      ? months
      : months + 1;
}
