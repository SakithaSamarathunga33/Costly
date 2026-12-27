import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../models/transaction_model.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/transaction_grouping.dart';
import '../money/date_group_header.dart';
import '../money/transaction_look.dart';
import '../money/transaction_tile.dart';

/// Day-grouped transaction slivers, straight on the page: each day's header
/// carries its net, and a hairline parts one day from the next.
///
/// One lazy [SliverList.builder] per day, so a
/// long month still builds only the rows on screen.
List<Widget> transactionGroupSlivers({
  required List<DayGroup> groups,
  required String currencySymbol,
  required List<Map<String, dynamic>> customCategories,
  required Set<String> selectedIds,
  required bool selectionMode,
  required bool useRelativeDayLabels,
  required ValueChanged<TransactionModel> onTap,
  required ValueChanged<TransactionModel> onLongPress,
  required ValueChanged<TransactionModel> onSwipeDelete,
  // Runs before the row leaves; false keeps it. Lets a split part ask
  // "this part or the whole bill" without dismissing a row it then keeps.
  Future<bool> Function(TransactionModel)? confirmSwipeDelete,
  ValueChanged<String>? onTagTap,
  Set<String> recurringTitles = const {},
  // id -> name. With more than one, the subtitle names the row's wallet.
  Map<String, String> walletNames = const {},
  String defaultWalletId = '',
}) {
  return [
    for (final (n, g) in groups.indexed)
      SliverPadding(
        padding: const EdgeInsets.only(bottom: 6),
        sliver: SliverList.builder(
          // Row 0 is the day's header.
          itemCount: g.items.length + 1,
          itemBuilder: (context, i) => i == 0
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (n > 0) const _DayRule(),
                    DateGroupHeader(
                      date: g.day,
                      net: g.net,
                      currencySymbol: currencySymbol,
                      useRelativeLabels: useRelativeDayLabels,
                    ),
                  ],
                )
              : _Row(
                  tx: g.items[i - 1],
                  currencySymbol: currencySymbol,
                  customCategories: customCategories,
                  selected: selectedIds.contains(g.items[i - 1].id),
                  selectionMode: selectionMode,
                  recurring: recurringTitles.contains(g.items[i - 1].title),
                  onTap: onTap,
                  onLongPress: onLongPress,
                  onSwipeDelete: onSwipeDelete,
                  confirmSwipeDelete: confirmSwipeDelete,
                  onTagTap: onTagTap,
                  walletNames: walletNames,
                  defaultWalletId: defaultWalletId,
                ),
        ),
      ),
  ];
}

class _DayRule extends StatelessWidget {
  const _DayRule();

  @override
  Widget build(BuildContext context) => Divider(
      height: 1,
      thickness: 1,
      indent: 6,
      endIndent: 6,
      color: context.colors.border);
}

// One DateFormat per clock style, not one per visible row.
final _timeFormats = <String, DateFormat>{};

DateFormat _timeFormat(bool use24Hour) => _timeFormats.putIfAbsent(
    '${Intl.defaultLocale}|$use24Hour',
    () => DateFormat(use24Hour ? 'HH:mm' : 'h:mm a'));

class _Row extends StatelessWidget {
  const _Row({
    required this.tx,
    required this.currencySymbol,
    required this.customCategories,
    required this.selected,
    required this.selectionMode,
    required this.recurring,
    required this.onTap,
    required this.onLongPress,
    required this.onSwipeDelete,
    required this.confirmSwipeDelete,
    required this.onTagTap,
    required this.walletNames,
    required this.defaultWalletId,
  });

  final TransactionModel tx;
  final String currencySymbol;
  final List<Map<String, dynamic>> customCategories;
  final bool selected;
  final bool selectionMode;
  final bool recurring;
  final ValueChanged<TransactionModel> onTap;
  final ValueChanged<TransactionModel> onLongPress;
  final Future<bool> Function(TransactionModel)? confirmSwipeDelete;
  final ValueChanged<TransactionModel> onSwipeDelete;
  final ValueChanged<String>? onTagTap;
  final Map<String, String> walletNames;
  final String defaultWalletId;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final time = _timeFormat(MediaQuery.alwaysUse24HourFormatOf(context))
        .format(tx.date);
    String wallet(String? id) => walletNames[id ?? defaultWalletId] ?? 'Wallet';
    final subtitle = tx.isTransfer
        ? '${transferLabel(tx, wallet)} · $time'
        : walletNames.length > 1
            ? '${wallet(tx.walletId)} · ${tx.category} · $time'
            : '${tx.category} · $time';
    final tile = TransactionTile(
      title: tx.title,
      subtitle: subtitle,
      amount: tx.amount,
      type: moneyTypeOf(tx),
      icon: transactionIcon(tx, customCategories),
      iconColor: transactionIconColor(tx, customCategories, colors),
      currencySymbol: currencySymbol,
      tags: tx.tags,
      selected: selected,
      selectionMode: selectionMode,
      recurring: recurring,
      split: tx.splitId != null,
      hasReceipt: tx.receiptUrl != null,
      showDivider: false,
      onTap: () => onTap(tx),
      onLongPress: () => onLongPress(tx),
      onTagTap: onTagTap,
      onSelect: () => onLongPress(tx),
      onDelete: () async {
        final ok = confirmSwipeDelete == null || await confirmSwipeDelete!(tx);
        if (ok) onSwipeDelete(tx);
      },
    );
    if (selectionMode) return tile;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Dismissible(
        key: ValueKey(tx.id),
        direction: DismissDirection.endToStart,
        confirmDismiss:
            confirmSwipeDelete == null ? null : (_) => confirmSwipeDelete!(tx),
        onDismissed: (_) => onSwipeDelete(tx),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: AppSpacing.xxl),
          decoration: BoxDecoration(
            color: colors.danger.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Icon(Symbols.delete_rounded, color: colors.danger),
        ),
        child: tile,
      ),
    );
  }
}
