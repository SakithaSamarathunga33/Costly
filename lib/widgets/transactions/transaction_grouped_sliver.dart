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

/// Day-grouped transaction slivers: one card per day (the Aurora theme), its
/// header carrying the day's net, then its rows separated by hairlines.
///
/// One [DecoratedSliver] per day around a lazy [SliverList.builder], so a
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
    for (final g in groups)
      SliverPadding(
        padding: const EdgeInsets.only(bottom: 14),
        sliver: _DayCard(
          sliver: SliverList.builder(
            // Row 0 is the day's header.
            itemCount: g.items.length + 1,
            itemBuilder: (context, i) => i == 0
                ? DateGroupHeader(
                    date: g.day,
                    net: g.net,
                    currencySymbol: currencySymbol,
                    useRelativeLabels: useRelativeDayLabels,
                  )
                : _Row(
                    tx: g.items[i - 1],
                    last: i == g.items.length,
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
      ),
  ];
}

/// The card a day's header and rows sit in: the app card surface, border
/// and shadow. It does not clip; each swipeable row clips itself.
class _DayCard extends StatelessWidget {
  const _DayCard({required this.sliver});

  final Widget sliver;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      sliver: SliverPadding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
        sliver: sliver,
      ),
    );
  }
}

// One DateFormat per clock style, not one per visible row.
final _timeFormats = <String, DateFormat>{};

DateFormat _timeFormat(bool use24Hour) => _timeFormats.putIfAbsent(
    '${Intl.defaultLocale}|$use24Hour',
    () => DateFormat(use24Hour ? 'HH:mm' : 'h:mm a'));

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
      showDivider: !last,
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
    // DecoratedSliver does not clip, and the tile is see-through: without
    // this the row slides out over the card's edge mid-swipe.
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
