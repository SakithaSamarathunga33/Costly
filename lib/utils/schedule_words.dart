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
  // The end day still counts, whatever the time on [from].
  if (end != null &&
      DateTime(end.year, end.month, end.day)
          .isBefore(DateTime(from.year, from.month, from.day))) {
    return 'No more payments after ${date(end)}';
  }
  final unit = switch (frequency) {
    'daily' => 'day',
    'weekly' => 'week',
    _ => 'month',
  };
  return 'Every $unit from ${date(from)}'
      '${end == null ? ', no end date' : ' until ${date(end)}'}';
}

/// The same day [months] later, held to the end of a shorter month.
DateTime monthsAfter(DateTime from, int months) {
  final lastDay = DateTime(from.year, from.month + months + 1, 0).day;
  return DateTime(
      from.year, from.month + months, from.day < lastDay ? from.day : lastDay);
}
