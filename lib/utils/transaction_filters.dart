import 'package:flutter/material.dart' show DateUtils;

import '../models/transaction_model.dart';
import '../widgets/transactions/transaction_filter_sheet.dart';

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
    final end = DateUtils.dateOnly(range.end).add(const Duration(days: 1));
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
