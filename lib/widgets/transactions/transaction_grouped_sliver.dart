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
import 'package:material_symbols_icons/symbols.dart';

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
    // Divider starts after the category icon (10 pad + 40 icon + 12 gap), plus the
    // checkbox column while selecting.
    final dividerIndent = selectionMode ? 96.0 : 62.0;

    Widget rowFor(TransactionModel tx) {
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
        radius: 0,
        onTap: () => onTap(tx),
        onLongPress: () => onLongPress(tx),
        onTagTap: onTagTap,
      );
      if (selectionMode) return tile;
      return Dismissible(
        key: ValueKey(tx.id),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => onSwipeDelete(tx),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: AppSpacing.xxl),
          color: colors.danger,
          child: Icon(Symbols.delete_rounded, color: colors.onPrimary),
        ),
        child: tile,
      );
    }

    // One card per day: header above, rows inside separated by hairlines.
    return SliverList.builder(
      itemCount: groups.length,
      itemBuilder: (context, gi) {
        final g = groups[gi];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DateGroupHeader(
              date: g.day,
              net: g.net,
              currencySymbol: currencySymbol,
              useRelativeLabels: useRelativeDayLabels,
            ),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < g.items.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, thickness: 1, indent: dividerIndent, color: colors.border),
                    rowFor(g.items[i]),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
