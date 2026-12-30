import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../models/transaction_model.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/transaction_grouping.dart';
import '../money/date_group_header.dart';
import '../money/transaction_look.dart';
import '../money/transaction_tile.dart';

/// Day-grouped transaction slivers, straight on the page: each day's header
/// carries its net, and a hairline parts one day from the next. With
/// [monthHeadings] each month's days sit under its name.
///
/// One lazy [SliverList.builder] for everything, so years of history still
/// build only the rows on screen.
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
  bool monthHeadings = false,
}) {
  // A DateTime is a month's heading, a DayGroup a day's header, the rest rows.
  final entries = <Object>[
    for (final (n, g) in groups.indexed) ...[
      if (monthHeadings &&
          (n == 0 || !DateUtils.isSameMonth(groups[n - 1].day, g.day)))
        g.day,
      g,
      ...g.items,
    ],
  ];
  return [
    SliverList.builder(
      itemCount: entries.length,
      itemBuilder: (context, i) => switch (entries[i]) {
        final DateTime month => _MonthHeading(month, first: i == 0),
        final DayGroup g => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (i > 0 && entries[i - 1] is TransactionModel) const _DayRule(),
              DateGroupHeader(
                date: g.day,
                net: g.net,
                currencySymbol: currencySymbol,
                useRelativeLabels: useRelativeDayLabels,
              ),
            ],
          ),
        final TransactionModel tx => _Row(
            tx: tx,
            currencySymbol: currencySymbol,
            customCategories: customCategories,
            selected: selectedIds.contains(tx.id),
            selectionMode: selectionMode,
            recurring: recurringTitles.contains(tx.title),
            onTap: onTap,
            onLongPress: onLongPress,
            onSwipeDelete: onSwipeDelete,
            confirmSwipeDelete: confirmSwipeDelete,
            onTagTap: onTagTap,
            walletNames: walletNames,
            defaultWalletId: defaultWalletId,
          ),
        _ => null,
      },
    ),
  ];
}

class _MonthHeading extends StatelessWidget {
  const _MonthHeading(this.month, {required this.first});

  final DateTime month;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(6, first ? 12 : 32, 6, 0),
        child: Semantics(
          header: true,
          child: Text(
            DateFormat('MMMM yyyy').format(month),
            style: AppTypography.titleLarge
                .copyWith(color: context.colors.textPrimary),
          ),
        ),
      );
}

class _DayRule extends StatelessWidget {
  const _DayRule();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
        child: Divider(height: 1, thickness: 1, color: context.colors.border),
      );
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
