import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../providers/budget_provider.dart';
import '../providers/debt_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/recurring_transaction_provider.dart';

/// Renaming or deleting a category rewrites budget limits, recurring templates
/// and pay-later plans on disk ([CategoryService]); this re-reads them into
/// their providers so the screens behind show the new name. A provider that
/// is not mounted (a test, a preview) is skipped.
Future<void> reloadCategoryDependents(BuildContext context) async {
  T? find<T>() {
    try {
      return context.read<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  final uid = find<ProfileProvider>()?.userId ?? '';
  if (uid.isEmpty) return;
  await Future.wait([
    if (find<BudgetProvider>() case final b?) b.reload(uid),
    if (find<RecurringTransactionProvider>() case final r?) r.reload(uid),
    if (find<DebtProvider>() case final d?) d.fetchDebts(uid),
  ]);
}
