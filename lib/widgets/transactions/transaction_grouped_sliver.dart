import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/transaction_model.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/constants.dart';
import '../../utils/transaction_grouping.dart';
import '../money/date_group_header.dart';
import '../money/money_text.dart';
import '../money/transaction_tile.dart';

class TransactionGroupedSliver extends StatelessWidget {
  const TransactionGroupedSliver({
    super.key,
    required this.groups,
    required this.currencySymbol,
    required this.customCategories,
    required this.selectedIds,
    required this.selectionMode,
    required this.useRelativeDayLabels,
    required this.onTap,
    required this.onLongPress,
    required this.onSwipeDelete,
    this.onTagTap,
  });

  final List<DayGroup> groups;
  final String currencySymbol;
  final List<Map<String, dynamic>> customCategories;
  final Set<String> selectedIds;
  final bool selectionMode;
  final bool useRelativeDayLabels;
  final ValueChanged<TransactionModel> onTap;
  final ValueChanged<TransactionModel> onLongPress;
  final ValueChanged<TransactionModel> onSwipeDelete;
  final ValueChanged<String>? onTagTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rows = <Object>[for (final g in groups) ...[g, ...g.items]];
    return SliverList.builder(
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final row = rows[i];
        if (row is DayGroup) {
          return DateGroupHeader(
            date: row.day,
            net: row.net,
            currencySymbol: currencySymbol,
            useRelativeLabels: useRelativeDayLabels,
          );
        }
        final tx = row as TransactionModel;
        final tile = TransactionTile(
          title: tx.title,
          subtitle: '${tx.category} · ${DateFormat('h:mm a').format(tx.date)}',
          amount: tx.amount,
          type: tx.type == 'income' ? MoneyType.income : MoneyType.expense,
          icon: getCategoryIconByName(tx.category, customCategories),
          iconColor: getCategoryColor(tx.category, customCategories),
          currencySymbol: currencySymbol,
          tags: tx.tags,
          selected: selectedIds.contains(tx.id),
          selectionMode: selectionMode,
          onTap: () => onTap(tx),
          onLongPress: () => onLongPress(tx),
          onTagTap: onTagTap,
        );
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: selectionMode
              ? tile
              : Dismissible(
                  key: ValueKey(tx.id),
                  direction: DismissDirection.endToStart,
                  onDismissed: (_) => onSwipeDelete(tx),
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: AppSpacing.xxl),
                    decoration: BoxDecoration(
                      color: colors.danger,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(Icons.delete_outline, color: colors.onPrimary),
                  ),
                  child: tile,
                ),
        );
      },
    );
  }
}
