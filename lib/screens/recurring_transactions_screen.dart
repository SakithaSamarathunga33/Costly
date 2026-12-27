import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/profile_provider.dart';
import '../providers/category_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../models/recurring_transaction_model.dart';
import 'recurring_form.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/attempt_write.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/inputs/app_switch.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/open_list.dart';
import '../widgets/layout/sky_marks.dart';
import '../widgets/money/money_text.dart';
import 'package:material_symbols_icons/symbols.dart';

class RecurringTransactionsScreen extends StatefulWidget {
  const RecurringTransactionsScreen({super.key});

  @override
  State<RecurringTransactionsScreen> createState() =>
      _RecurringTransactionsScreenState();
}

class _RecurringTransactionsScreenState
    extends State<RecurringTransactionsScreen> {
  String _tab = 'all';

  /// Monthly-equivalent amount of an active item (daily ×30, weekly ×52/12).
  double _monthly(RecurringTransactionModel r) =>
      r.amount *
      switch (r.frequency) {
        'daily' => 30.0,
        'weekly' => 52 / 12,
        _ => 1.0,
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final provider = context.watch<RecurringTransactionProvider>();
    final auth = context.watch<ProfileProvider>();
    final customCats = context.watch<CategoryProvider>().customCategories;
    final symbol = auth.currencySymbol;
    final all = provider.items;
    final active = all.where((r) => r.isActive);
    final income = active
        .where((r) => r.type == 'income')
        .fold<double>(0, (s, r) => s + _monthly(r));
    final expense = active
        .where((r) => r.type == 'expense')
        .fold<double>(0, (s, r) => s + _monthly(r));
    final list = all.where((r) => _tab == 'all' || r.type == _tab).toList();
    final net = income - expense;

    // The active payments by due date; the first is what comes next.
    final upcoming = active.toList()
      ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
    final next = upcoming.isEmpty ? null : upcoming.first;
    String money(double v) =>
        AppMoneyFormat.currency(symbol, v, decimalDigits: 0);

    return AppScaffold(
      sky: next == null
          ? null
          : PaymentOrbit(
              count: upcoming.length, label: _shortDate(next.nextDueDate)),
      aurora: AuroraPageHeader(
        title: 'Recurring',
        gap: next == null ? 12 : PaymentOrbit.height,
        // Net monthly impact of the active templates, signed.
        figure: all.isEmpty && (provider.isLoading || provider.error != null)
            ? null
            : '${net < 0 ? '− ' : net > 0 ? '+ ' : ''}'
                '${money(net.abs())}',
        figureColor: net > 0
            ? colors.income
            : net < 0
                ? colors.expense
                : null,
        figureCaption: income > 0 && expense > 0
            ? 'each month · ${money(income)} in, ${money(expense)} out'
            : 'each month',
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          provider.isLoading && all.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : provider.error != null && all.isEmpty
                  ? Center(
                      child: ErrorState(
                        message: provider.error!,
                        onRetry: () => provider.fetchAndProcess(auth.userId),
                      ),
                    )
                  : all.isEmpty
                      ? Center(
                          child: ListView(
                            shrinkWrap: true,
                            children: [
                              EmptyState(
                                icon: Symbols.repeat_rounded,
                                title: 'No recurring transactions',
                                subtitle:
                                    'Add salary, subscriptions\nand bills once.',
                                actionLabel: 'Add recurring',
                                onAction: () =>
                                    _showSheet(context, auth.userId),
                              )
                            ],
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.only(top: 6, bottom: 110),
                          children: [
                            if (next != null) ...[
                              _NextUp(
                                  item: next,
                                  symbol: symbol,
                                  customCats: customCats,
                                  onTap: () => _showSheet(context, auth.userId,
                                      existing: next)),
                              const SizedBox(height: 20),
                            ],
                            SegmentedToggle<String>(
                              filled: true,
                              options: const [
                                SegmentOption('all', 'All'),
                                SegmentOption('income', 'Income'),
                                SegmentOption('expense', 'Expenses'),
                              ],
                              value: _tab,
                              onChanged: (v) => setState(() => _tab = v),
                            ),
                            const SizedBox(height: 8),
                            if (list.isNotEmpty)
                              OpenList(indent: 56, children: [
                                for (final item in list)
                                  _RecurringTile(
                                    item: item,
                                    symbol: symbol,
                                    customCats: customCats,
                                    onToggle: () => attemptWrite(
                                      context,
                                      () => provider.toggleActive(item),
                                      failure: "Couldn't update ${item.title}",
                                    ),
                                    onEdit: () => _showSheet(
                                        context, auth.userId,
                                        existing: item),
                                    onDelete: () async {
                                      final ok = await showConfirmDialog(
                                        context,
                                        title: 'Delete "${item.title}"?',
                                        message:
                                            "Future transactions won't be created. Past ones stay.",
                                        confirmLabel: 'Delete',
                                        destructive: true,
                                      );
                                      if (!ok || !context.mounted) return;
                                      final deleted = await attemptWrite(
                                        context,
                                        () => provider.delete(item.id),
                                        failure:
                                            "Couldn't delete ${item.title}",
                                      );
                                      if (deleted && context.mounted) {
                                        showTopToast(
                                            context, '${item.title} deleted');
                                      }
                                    },
                                  ),
                              ]),
                          ],
                        ),
          Positioned(
            right: 0,
            bottom: 24,
            child: AppFab(
              label: 'Add recurring transaction',
              onPressed: () => _showSheet(context, auth.userId),
            ),
          ),
        ],
      ),
    );
  }

  void _showSheet(BuildContext context, String userId,
      {RecurringTransactionModel? existing}) {
    showAppBottomSheet<void>(
      context,
      title: existing != null ? 'Edit recurring' : 'Add recurring',
      child: RecurringForm(userId: userId, existing: existing),
    );
  }
}

/// The year only when it is not this one.
String _shortDate(DateTime d) =>
    DateFormat(d.year == DateTime.now().year ? 'd MMM' : 'd MMM yyyy')
        .format(d);

/// "Monthly", from the stored 'monthly'.
String _frequency(RecurringTransactionModel r) =>
    r.frequency[0].toUpperCase() + r.frequency.substring(1);

Widget _amount(
        BuildContext context, RecurringTransactionModel item, String symbol) =>
    FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: MoneyText(
        amount: item.amount,
        type: item.type == 'income' ? MoneyType.income : MoneyType.expense,
        size: MoneySize.body,
        currencySymbol: symbol,
        colorOverride: item.type == 'income'
            ? context.colors.income
            : context.colors.expense,
      ),
    );

/// The payment due soonest, with the day in words when it is close.
class _NextUp extends StatelessWidget {
  const _NextUp({
    required this.item,
    required this.symbol,
    required this.customCats,
    required this.onTap,
  });

  final RecurringTransactionModel item;
  final String symbol;
  final List<Map<String, dynamic>> customCats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final large = MediaQuery.textScalerOf(context).scale(16) / 16 > 1.3;
    final days = DateUtils.dateOnly(item.nextDueDate)
        .difference(DateUtils.dateOnly(DateTime.now()))
        .inHours;
    final day = switch ((days / 24).round()) {
      0 => 'Today',
      1 => 'Tomorrow',
      _ => _shortDate(item.nextDueDate),
    };
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Next up',
              style: AppTypography.titleMedium
                  .copyWith(color: colors.textPrimary)),
          const SizedBox(height: 12),
          Row(
            children: [
              CategoryIcon(
                icon: getCategoryIconByName(item.category, customCats),
                color: getCategoryColor(item.category, customCats),
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLarge
                            .copyWith(color: colors.textPrimary)),
                    const SizedBox(height: 2),
                    Text('$day · ${_frequency(item)}',
                        style: AppTypography.bodySmall
                            .copyWith(color: colors.textSecondary)),
                    if (large) ...[
                      const SizedBox(height: 4),
                      _amount(context, item, symbol),
                    ],
                  ],
                ),
              ),
              if (!large) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: _amount(context, item, symbol)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// One template; a tap edits it.
class _RecurringTile extends StatelessWidget {
  final RecurringTransactionModel item;
  final String symbol;
  final List<Map<String, dynamic>> customCats;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _RecurringTile({
    required this.item,
    required this.symbol,
    required this.customCats,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final small = AppTypography.bodySmall.copyWith(color: colors.textSecondary);
    final large = MediaQuery.textScalerOf(context).scale(16) / 16 > 1.3;
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppSwitch(
            label: 'Active, ${item.title}',
            value: item.isActive,
            onChanged: (_) => onToggle(),
            width: 44,
            height: 26),
        PopupMenuButton<String>(
          tooltip: 'More options for ${item.title}',
          icon: Icon(Symbols.more_vert_rounded,
              size: 21, color: colors.textSecondary),
          onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'edit',
              child: Row(children: [
                Icon(Symbols.edit_rounded, size: 20, color: colors.textPrimary),
                const SizedBox(width: 10),
                const Text('Edit',
                    style: TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Row(children: [
                Icon(Symbols.delete_rounded, size: 20, color: colors.danger),
                const SizedBox(width: 10),
                Text('Delete',
                    style: TextStyle(
                        color: colors.danger, fontWeight: FontWeight.w600)),
              ]),
            ),
          ],
        ),
      ],
    );
    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Column(
          children: [
            Row(
              children: [
                CategoryIcon(
                  icon: getCategoryIconByName(item.category, customCats),
                  color: getCategoryColor(item.category, customCats),
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLarge.copyWith(
                              fontWeight: FontWeight.w600,
                              color: item.isActive
                                  ? colors.textPrimary
                                  : colors.textSecondary)),
                      const SizedBox(height: 2),
                      if (item.isActive)
                        Text(
                            '${_frequency(item)} · next '
                            '${_shortDate(item.nextDueDate)}',
                            style: small)
                      else
                        // A word and an icon, never just a dimmed row.
                        Row(children: [
                          Icon(Symbols.pause_circle_rounded,
                              size: 14, color: colors.textSecondary),
                          const SizedBox(width: 4),
                          Flexible(child: Text('Paused', style: small)),
                        ]),
                      if (item.endDate case final end?)
                        Text('Ends ${DateFormat('MMM yyyy').format(end)}',
                            style: small),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 130),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: _amount(context, item, symbol),
                      ),
                      if (!large) controls,
                    ],
                  ),
                ),
              ],
            ),
            if (large) Align(alignment: Alignment.centerRight, child: controls),
          ],
        ),
      ),
    );
  }
}
