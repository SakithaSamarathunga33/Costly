import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/profile_provider.dart';
import '../providers/category_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../models/recurring_transaction_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/attempt_write.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/inputs/app_switch.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/category_selector.dart';
import '../widgets/inputs/filter_chip_row.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/inputs/wallet_picker.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/layout/section_header.dart';
import '../widgets/money/category_icon.dart';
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

    return AppScaffold(
      aurora: AuroraPageHeader(
        title: 'Recurring',
        // Net monthly impact of the active templates, signed in neutral ink;
        // the card below splits it into income and expenses.
        figure: all.isEmpty && (provider.isLoading || provider.error != null)
            ? null
            : '${net < 0 ? '− ' : net > 0 ? '+ ' : ''}'
                '${AppMoneyFormat.currency(symbol, net.abs(), decimalDigits: 0)}',
        figureCaption: '/ month',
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
                            _MonthlySummary(
                              income: income,
                              expense: expense,
                              activeCount: active.length,
                              symbol: symbol,
                            ),
                            const SizedBox(height: 16),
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
                            const SizedBox(height: 20),
                            SectionHeader(
                              label:
                                  '${list.length} template${list.length == 1 ? '' : 's'}',
                            ),
                            const SizedBox(height: 8),
                            if (list.isNotEmpty)
                              _GroupCard(children: [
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
      child: _RecurringForm(userId: userId, existing: existing),
    );
  }
}

/// Tinted card with the active templates' monthly income and expenses. Each
/// figure carries a sign and a word, so it reads without colour.
class _MonthlySummary extends StatelessWidget {
  final double income;
  final double expense;
  final int activeCount;
  final String symbol;

  const _MonthlySummary({
    required this.income,
    required this.expense,
    required this.activeCount,
    required this.symbol,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    Widget figure(String label, String amount, Color tone, IconData icon,
            Color amountColor) =>
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tone.withValues(alpha: colors.isDark ? 0.18 : 0.12),
              ),
              child: Icon(icon, size: 20, color: tone),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      amount,
                      style: AppTypography.moneyStyle(MoneySize.headline)
                          .copyWith(fontSize: 20, color: amountColor),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

    final incomeText =
        '+ ${AppMoneyFormat.currency(symbol, income, decimalDigits: 0)}';
    final expenseText =
        '− ${AppMoneyFormat.currency(symbol, expense, decimalDigits: 0)}';
    return Semantics(
      container: true,
      label: 'Monthly impact of $activeCount active. '
          'Income $incomeText, expenses $expenseText',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: colors.border),
          boxShadow: AppShadows.card(colors),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Symbols.repeat_rounded, size: 18, color: colors.lavender),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Monthly impact',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelMedium
                          .copyWith(color: colors.textSecondary)),
                ),
                const SizedBox(width: 8),
                Text('$activeCount active',
                    style: AppTypography.bodySmall
                        .copyWith(color: colors.textSecondary)),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: figure('Income', incomeText, colors.income,
                      Symbols.south_west_rounded, colors.income),
                ),
                Container(
                  width: 1,
                  height: 40,
                  margin: const EdgeInsets.symmetric(horizontal: 10),
                  color: colors.border,
                ),
                Expanded(
                  child: figure('Expenses', expenseText, colors.expense,
                      Symbols.north_east_rounded, colors.expense),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Rows in one card with hairline dividers (the Aurora list look).
class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            for (final (i, row) in children.indexed) ...[
              if (i > 0)
                Divider(
                    height: 1,
                    thickness: 1,
                    indent: 70,
                    endIndent: 14,
                    color: colors.border),
              row,
            ],
          ],
        ),
      ),
    );
  }
}

/// One template as a row of the group card; a tap edits it.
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
    final isIncome = item.type == 'income';
    final freq = item.frequency[0].toUpperCase() + item.frequency.substring(1);
    final next = item.nextDueDate;
    final nextLabel =
        DateFormat(next.year == DateTime.now().year ? 'd MMM' : 'd MMM yyyy')
            .format(next);
    // Paused is a word and an icon, never just a dimmed row.
    final status = item.isActive ? colors.lavender : colors.textSecondary;
    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 8, 6),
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
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLarge.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary)),
                      const SizedBox(height: 2),
                      Text(
                        '$freq · next $nextLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall
                            .copyWith(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: MoneyText(
                        amount: item.amount,
                        type: isIncome ? MoneyType.income : MoneyType.expense,
                        size: MoneySize.body,
                        currencySymbol: symbol,
                        colorOverride:
                            isIncome ? colors.income : colors.expense,
                      ),
                    ),
                  ),
                ),
                Icon(Symbols.chevron_right_rounded,
                    size: 20, color: colors.textSecondary),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color:
                          status.withValues(alpha: colors.isDark ? 0.16 : 0.10),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                            item.isActive
                                ? Symbols.check_circle_rounded
                                : Symbols.pause_circle_rounded,
                            size: 14,
                            color: status),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(item.isActive ? 'Active' : 'Paused',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelMedium.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: status)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.endDate == null
                        ? 'No end'
                        : 'Ends ${DateFormat('MMM yyyy').format(item.endDate!)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall
                        .copyWith(color: colors.textSecondary),
                  ),
                ),
                AppSwitch(
                    value: item.isActive,
                    onChanged: (_) => onToggle(),
                    width: 44,
                    height: 26),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  icon: Icon(Symbols.more_vert_rounded,
                      size: 21, color: colors.textSecondary),
                  color: colors.surface,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(children: [
                        Icon(Symbols.edit_rounded,
                            size: 20, color: colors.textPrimary),
                        const SizedBox(width: 10),
                        const Text('Edit',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                      ]),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(children: [
                        Icon(Symbols.delete_rounded,
                            size: 20, color: colors.danger),
                        const SizedBox(width: 10),
                        Text('Delete',
                            style: TextStyle(
                                color: colors.danger,
                                fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecurringForm extends StatefulWidget {
  final String userId;
  final RecurringTransactionModel? existing;
  const _RecurringForm({required this.userId, this.existing});

  @override
  State<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends State<_RecurringForm> {
  static const _durations = ['3m', '6m', '12m', 'custom', 'none'];
  static const _durationLabels = [
    '3 months',
    '6 months',
    '12 months',
    'Custom',
    'No end'
  ];

  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  final TextEditingController _customMonthsCtrl = TextEditingController();
  late String _type;
  late String _category;
  late String _frequency;
  late String _duration; // '3m','6m','12m','custom','none'
  late DateTime _startDate;
  String? _walletId;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? 'expense';
    _category = e?.category ?? 'Food';
    _frequency = e?.frequency ?? 'monthly';
    _startDate = e?.nextDueDate ?? DateTime.now();
    _walletId = e?.walletId;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _amountCtrl = TextEditingController(
      text: e == null
          ? ''
          : (e.amount == e.amount.roundToDouble()
              ? e.amount.toStringAsFixed(0)
              : e.amount.toStringAsFixed(2)),
    );

    // Determine initial duration from existing endDate
    if (e == null || e.endDate == null) {
      _duration = e == null ? '3m' : 'none';
    } else {
      final months = (e.endDate!.year - e.nextDueDate.year) * 12 +
          (e.endDate!.month - e.nextDueDate.month);
      if (months == 3) {
        _duration = '3m';
      } else if (months == 6) {
        _duration = '6m';
      } else if (months == 12) {
        _duration = '12m';
      } else {
        _duration = 'custom';
        _customMonthsCtrl.text = months.toString();
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _customMonthsCtrl.dispose();
    super.dispose();
  }

  List<CategoryOption> _options(CategoryProvider cats) => (_type == 'expense'
          ? cats.allExpenseCategories
          : cats.allIncomeCategories)
      .map(CategoryOption.fromMap)
      .toList();

  DateTime? get _computedEndDate {
    if (_duration == 'none') return null;
    int months;
    if (_duration == 'custom') {
      months = int.tryParse(_customMonthsCtrl.text.trim()) ?? 0;
      if (months <= 0) return null;
    } else {
      months = int.parse(_duration.replaceAll('m', ''));
    }
    return DateTime(_startDate.year, _startDate.month + months, _startDate.day);
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (title.isEmpty || amount <= 0) {
      showTopToast(context, 'Enter a valid title and amount', isError: true);
      return;
    }
    if (_duration == 'custom') {
      final m = int.tryParse(_customMonthsCtrl.text.trim()) ?? 0;
      if (m <= 0) {
        showTopToast(context, 'Enter a valid number of months', isError: true);
        return;
      }
    }
    setState(() => _saving = true);
    try {
      final provider = context.read<RecurringTransactionProvider>();
      if (_isEdit) {
        final updated = widget.existing!.copyWith(
          title: title,
          amount: amount,
          type: _type,
          category: _category,
          frequency: _frequency,
          nextDueDate: _startDate,
          anchorDay: _startDate.day,
          endDate: _computedEndDate,
          walletId: _walletId,
        );
        await provider.updateItem(updated);
        if (!mounted) return;
        Navigator.pop(context);
        showTopToast(context, 'Recurring transaction updated!');
      } else {
        await provider.add(
          userId: widget.userId,
          title: title,
          amount: amount,
          type: _type,
          category: _category,
          frequency: _frequency,
          startDate: _startDate,
          endDate: _computedEndDate,
          walletId: _walletId,
        );
        if (!mounted) return;
        Navigator.pop(context);
        showTopToast(context, 'Recurring transaction added!');
      }
    } catch (e) {
      if (!mounted) return;
      showTopToast(context, 'Failed to save', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Field-like pill: icon, value and a down chevron, as in the add sheet.
  Widget _dropPill(BuildContext context,
      {required IconData icon, required String text}) {
    final colors = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
      decoration: BoxDecoration(
        color: colors.isDark ? colors.surfaceVariant : colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      child: Row(children: [
        Icon(icon, size: 20, color: colors.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelLarge.copyWith(
                  fontWeight: FontWeight.w500, color: colors.textPrimary)),
        ),
        Icon(Symbols.expand_more_rounded,
            size: 20, color: colors.textSecondary),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final walletProvider = context.watch<WalletProvider>();
    final cats = context.watch<CategoryProvider>();
    final options = _options(cats);
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(t.toUpperCase(),
              style: AppTypography.labelSmall
                  .copyWith(color: colors.textSecondary)),
        );
    final dueLabel = DateFormat('d MMM yyyy').format(_startDate);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedToggle<String>(
          options: [
            SegmentOption('expense', 'Expense',
                icon: Symbols.north_east_rounded, iconColor: colors.expense),
            SegmentOption('income', 'Income',
                icon: Symbols.south_west_rounded, iconColor: colors.income),
          ],
          value: _type,
          height: 52,
          onChanged: (t) => setState(() {
            _type = t;
            final o = _options(cats);
            _category = o.isEmpty ? '' : o.first.name;
          }),
        ),
        const SizedBox(height: 16),
        AppTextField(
            label: 'Title',
            controller: _titleCtrl,
            hint: 'e.g. Netflix',
            prefixIcon: Symbols.edit_rounded),
        const SizedBox(height: 12),
        AppTextField(
          label: 'Amount',
          controller: _amountCtrl,
          hint: '0',
          prefixIcon: Symbols.payments_rounded,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 20),
        label('Category'),
        CategorySelector(
          options: options,
          selected: _category,
          onSelected: (n) => setState(() => _category = n),
        ),
        const SizedBox(height: 20),
        label('Frequency'),
        SegmentedToggle<String>(
          options: const [
            SegmentOption('daily', 'Daily'),
            SegmentOption('weekly', 'Weekly'),
            SegmentOption('monthly', 'Monthly'),
          ],
          value: _frequency,
          onChanged: (f) => setState(() => _frequency = f),
        ),
        const SizedBox(height: 20),
        label('Duration'),
        FilterChipRow(
          labels: _durationLabels,
          selectedIndex: _durations.indexOf(_duration),
          onSelected: (i) => setState(() => _duration = _durations[i]),
        ),
        if (_duration == 'custom') ...[
          const SizedBox(height: 12),
          AppTextField(
            label: 'Number of months',
            controller: _customMonthsCtrl,
            hint: 'e.g. 9',
            prefixIcon: Symbols.event_repeat_rounded,
            keyboardType: TextInputType.number,
          ),
        ],
        if (walletProvider.hasMany) ...[
          const SizedBox(height: 20),
          label('Wallet'),
          Builder(builder: (context) {
            final name =
                (walletProvider.byId(_walletId) ?? walletProvider.defaultWallet)
                    .name;
            return Tappable(
              label: 'Wallet: $name',
              radius: AppRadius.md,
              onTap: () async {
                final picked = await showWalletPicker(context,
                    wallets: [
                      for (final w in walletProvider.wallets)
                        WalletOption(
                            id: w.id,
                            name: w.name,
                            iconKey: w.icon,
                            colorValue: w.color,
                            bank: w.bank),
                    ],
                    selectedId: _walletId ?? walletProvider.defaultWallet.id);
                if (picked != null) setState(() => _walletId = picked);
              },
              child: _dropPill(context,
                  icon: Symbols.account_balance_wallet_rounded, text: name),
            );
          }),
        ],
        const SizedBox(height: 20),
        label('Next due'),
        Tappable(
          label: 'Next due: $dueLabel',
          radius: AppRadius.md,
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _startDate,
              firstDate: DateTime.now().subtract(const Duration(days: 365)),
              lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
            );
            if (picked != null) setState(() => _startDate = picked);
          },
          child: _dropPill(context,
              icon: Symbols.calendar_today_rounded, text: dueLabel),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
            label: _isEdit ? 'Update' : 'Save',
            loading: _saving,
            trailingArrow: true,
            onPressed: _saving ? null : _save),
      ],
    );
  }
}
