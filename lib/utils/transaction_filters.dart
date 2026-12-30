import 'package:flutter/material.dart' show DateTimeRange, DateUtils;
import 'package:intl/intl.dart';

import '../models/transaction_model.dart';
import '../widgets/transactions/transaction_filter_sheet.dart';

/// Every date a record can hold (a backup's must fall in 1900-2200 too), so
/// "All time" is a range like any other rather than a missing one.
final kAllTime = DateTimeRange(start: DateTime(1900), end: DateTime(2200));

bool _isWholeMonth(DateTimeRange r) =>
    r.start.day == 1 &&
    DateUtils.isSameDay(r.end, DateTime(r.start.year, r.start.month + 1, 0));

DateTimeRange monthRange(DateTime month) => DateTimeRange(
    start: DateTime(month.year, month.month),
    end: DateTime(month.year, month.month + 1, 0));

(String, String) _days(DateTimeRange r) => (
      DateFormat(r.start.year == r.end.year ? 'd MMM' : 'd MMM yyyy')
          .format(r.start),
      DateFormat('d MMM yyyy').format(r.end),
    );

/// [r] as a label: "All time", "November 2026" or "7 Dec – 13 Dec 2026".
String periodLabel(DateTimeRange r) {
  if (r == kAllTime) return 'All time';
  if (_isWholeMonth(r)) return DateFormat('MMMM yyyy').format(r.start);
  final (from, to) = _days(r);
  return DateUtils.isSameDay(r.start, r.end) ? to : '$from – $to';
}

/// [r] at the end of a sentence: "in November 2026", "from 7 Dec to …".
String periodPhrase(DateTimeRange r) {
  if (r == kAllTime) return 'in any month';
  if (_isWholeMonth(r)) return 'in ${periodLabel(r)}';
  final (from, to) = _days(r);
  return DateUtils.isSameDay(r.start, r.end) ? 'on $to' : 'from $from to $to';
}

/// Applies the Activity filter sheet's choices: type (1 income, 2 expense,
/// 3 transfer), date range, categories, amount range and wallets.
///
/// A row with no wallet belongs to [defaultWalletId]; a transfer matches a
/// wallet filter on either side.
List<TransactionModel> applyTransactionFilters(
  List<TransactionModel> list,
  TransactionFilters f, {
  required String defaultWalletId,
}) {
  var out = switch (f.typeIndex) {
    1 => list.where((t) => t.type == 'income'),
    2 => list.where((t) => t.type == 'expense'),
    3 => list.where((t) => t.isTransfer),
    _ => list.where((_) => true),
  };
  final range = f.range;
  if (range != null) {
    final start = DateUtils.dateOnly(range.start);
    final end = DateUtils.addDaysToDate(range.end, 1);
    out = out.where((t) => !t.date.isBefore(start) && t.date.isBefore(end));
  }
  if (f.categories.isNotEmpty) {
    out = out.where((t) => f.categories.contains(t.category));
  }
  if (f.maxAmount != null) {
    out = out.where((t) => t.amount >= f.minAmount && t.amount <= f.maxAmount!);
  }
  if (f.walletIds.isNotEmpty) {
    out = out.where((t) =>
        f.walletIds.contains(t.walletId ?? defaultWalletId) ||
        (t.toWalletId != null && f.walletIds.contains(t.toWalletId)));
  }
  return out.toList();
}
