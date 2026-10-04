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

/// Day-grouped transaction slivers: a pinned header carrying the day's net,
/// then its rows, each on its own card with a chevron.
///
/// Returns the slivers rather than a single widget so the pinned headers are
/// direct children of the viewport — that is what makes each new day's header
/// push the previous one off the top.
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
    for (final g in groups) ...[
      SliverPersistentHeader(
        pinned: true,
        delegate: StickyDateHeader(
          date: g.day,
          net: g.net,
          currencySymbol: currencySymbol,
          useRelativeLabels: useRelativeDayLabels,
        ),
      ),
      SliverList.builder(
        itemCount: g.items.length,
        itemBuilder: (context, i) => _Row(
          tx: g.items[i],
          last: i == g.items.length - 1,
          currencySymbol: currencySymbol,
          customCategories: customCategories,
          selected: selectedIds.contains(g.items[i].id),
          selectionMode: selectionMode,
          recurring: recurringTitles.contains(g.items[i].title),
          onTap: onTap,
          onLongPress: onLongPress,
          onSwipeDelete: onSwipeDelete,
          confirmSwipeDelete: confirmSwipeDelete,
          onTagTap: onTagTap,
          walletNames: walletNames,
          defaultWalletId: defaultWalletId,
        ),
      ),
    ],
  ];
}

class _Row extends StatelessWidget {
  const _Row({
    required this.tx,
    required this.last,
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
  final bool last;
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
    final time = DateFormat(
            MediaQuery.alwaysUse24HourFormatOf(context) ? 'HH:mm' : 'h:mm a')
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
      card: true,
      radius: AppRadius.lg,
      onTap: () => onTap(tx),
      onLongPress: () => onLongPress(tx),
      onTagTap: onTagTap,
      onSelect: () => onLongPress(tx),
      onDelete: () async {
        final ok = confirmSwipeDelete == null || await confirmSwipeDelete!(tx);
        if (ok) onSwipeDelete(tx);
      },
    );
    final spaced = Padding(
      padding: EdgeInsets.only(bottom: last ? 4 : 8),
      child: tile,
    );
    if (selectionMode) return spaced;
    return Dismissible(
      key: ValueKey(tx.id),
      direction: DismissDirection.endToStart,
      confirmDismiss:
          confirmSwipeDelete == null ? null : (_) => confirmSwipeDelete!(tx),
      onDismissed: (_) => onSwipeDelete(tx),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.xxl),
        margin: EdgeInsets.only(bottom: last ? 4 : 8),
        decoration: BoxDecoration(
          color: colors.danger.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Icon(Symbols.delete_rounded, color: colors.danger),
      ),
      child: spaced,
    );
  }
}
