import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../providers/category_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/transaction_tile.dart';

/// What `/category_transactions` lists: one category of one type, over the
/// period Analytics is showing ([period] names it, e.g. "This month").
class CategoryTransactionsArgs {
  const CategoryTransactionsArgs(
      {required this.category, required this.type, required this.period});

  final String category;
  final String type;
  final String period;
}

/// Every transaction of a category in the month or range picked on
/// Analytics, newest first. Live: an edit or delete shows straight away.
class CategoryTransactionsScreen extends StatelessWidget {
  const CategoryTransactionsScreen({super.key, required this.args});

  final CategoryTransactionsArgs args;

  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final symbol =
        context.select<ProfileProvider, String>((p) => p.currencySymbol);
    final customCats = context.watch<CategoryProvider>().customCategories;
    final income = args.type == 'income';
    final list = tx.filteredTransactions
        .where((t) => t.type == args.type && t.category == args.category)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final total = list.fold<double>(0, (s, t) => s + t.amount);
    final n = list.length;
    final day = DateFormat('EEE, d MMM');

    return AppScaffold(
      aurora: AuroraPageHeader(
        title: args.category,
        figure: '${income ? '+ ' : '− '}'
            '${AppMoneyFormat.currency(symbol, total)}',
      ),
      body: list.isEmpty
          ? const EmptyState(
              icon: Symbols.receipt_long_rounded,
              title: 'Nothing here now',
              subtitle: 'No transactions left in this category\nfor this '
                  'period.',
            )
          : ListView.builder(
              padding: const EdgeInsets.only(top: 12, bottom: AppSpacing.huge),
              itemCount: n + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                        '${args.period} · $n transaction${n == 1 ? '' : 's'}',
                        style: AppTypography.bodyMedium
                            .copyWith(color: context.colors.textSecondary)),
                  );
                }
                final t = list[i - 1];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TransactionTile(
                    card: true,
                    radius: AppRadius.lg,
                    title: t.title,
                    subtitle: day.format(t.date),
                    amount: t.amount,
                    type: income ? MoneyType.income : MoneyType.expense,
                    icon: getCategoryIconByName(t.category, customCats),
                    iconColor: getCategoryColor(t.category, customCats),
                    currencySymbol: symbol,
                    tags: t.tags,
                    split: t.splitId != null,
                    hasReceipt: t.receiptUrl != null,
                    onTap: () => Navigator.pushNamed(
                        context, '/edit_transaction',
                        arguments: t),
                  ),
                );
              },
            ),
    );
  }
}
