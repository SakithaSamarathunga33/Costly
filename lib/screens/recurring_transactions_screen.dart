import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../providers/category_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../models/recurring_transaction_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/inputs/app_switch.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/category_selector.dart';
import '../widgets/inputs/filter_chip_row.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/inputs/wallet_picker.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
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
    final colors = context.colors;
    final provider = context.watch<RecurringTransactionProvider>();
    final auth = context.watch<AuthProvider>();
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

    return AppScaffold(
      topBar: const AppTopBar.standard(title: 'Recurring'),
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
                            AppCard(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  Icon(Symbols.repeat_rounded,
                                      size: 20, color: colors.lavender),
                                  const SizedBox(width: 10),
                                  Text('Monthly impact:',
                                      style: AppTypography.labelMedium.copyWith(
                                          fontSize: 12,
                                          color: colors.textSecondary)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: Text.rich(
                                        TextSpan(
                                          style: AppTypography.labelMedium
                                              .copyWith(
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures()
                                            ],
                                          ),
                                          children: [
                                            TextSpan(
                                              text:
                                                  '+ ${AppMoneyFormat.currency(symbol, income, decimalDigits: 0)}',
                                              style: TextStyle(
                                                  color: colors.income),
                                            ),
                                            const TextSpan(text: '   '),
                                            TextSpan(
                                              text:
                                                  '− ${AppMoneyFormat.currency(symbol, expense, decimalDigits: 0)}',
                                              style: TextStyle(
                                                  color: colors.textPrimary),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            SegmentedToggle<String>(
                              options: const [
                                SegmentOption('all', 'All'),
                                SegmentOption('income', 'Income'),
                                SegmentOption('expense', 'Expenses'),
                              ],
                              value: _tab,
                              onChanged: (v) => setState(() => _tab = v),
                            ),
                            const SizedBox(height: 16),
                            for (final item in list)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: _RecurringTile(
                                  item: item,
                                  symbol: symbol,
                                  customCats: customCats,
                                  onToggle: () => provider.toggleActive(item),
                                  onEdit: () => _showSheet(context, auth.userId,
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
                                    await provider.delete(item.id);
                                    if (context.mounted) {
                                      showTopToast(
                                          context, '${item.title} deleted');
                                    }
                                  },
                                ),
                              ),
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
    return Opacity(
      opacity: item.isActive ? 1 : 0.5,
      child: AppCard(
        padding: const EdgeInsets.all(16),
        onTap: onEdit,
        child: Column(
          children: [
            Row(
              children: [
                CategoryIcon(
                  icon: getCategoryIconByName(item.category, customCats),
                  color: getCategoryColor(item.category, customCats),
                  size: 42,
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
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              freq.toUpperCase(),
                              style: AppTypography.labelSmall.copyWith(
                                  fontSize: 11,
                                  letterSpacing: 0.8,
                                  color: colors.lavender),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              'Next: ${DateFormat('d MMM yyyy').format(item.nextDueDate)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.bodySmall.copyWith(
                                  fontSize: 12, color: colors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                MoneyText(
                  amount: item.amount,
                  type: isIncome ? MoneyType.income : MoneyType.expense,
                  currencySymbol: symbol,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: colors.border))),
              margin: const EdgeInsets.only(top: 7),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.endDate == null
                          ? 'No end'
                          : 'Ends ${DateFormat('MMM yyyy').format(item.endDate!)}',
                      style: AppTypography.labelMedium
                          .copyWith(fontSize: 12, color: colors.textSecondary),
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
                        size: 21, color: colors.textDisabled),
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
  static const _freqs = ['daily', 'weekly', 'monthly'];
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

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final walletProvider = context.watch<WalletProvider>();
    final cats = context.watch<CategoryProvider>();
    final options = _options(cats);
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Text(t,
              style: AppTypography.labelMedium
                  .copyWith(color: colors.textSecondary)),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedToggle<String>(
          options: const [
            SegmentOption('expense', 'Expense'),
            SegmentOption('income', 'Income')
          ],
          value: _type,
          onChanged: (t) => setState(() {
            _type = t;
            final o = _options(cats);
            _category = o.isEmpty ? '' : o.first.name;
          }),
        ),
        const SizedBox(height: 16),
        AppTextField(
            label: 'Title', controller: _titleCtrl, hint: 'e.g. Netflix'),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Amount',
          controller: _amountCtrl,
          hint: '0',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 16),
        label('Category'),
        CategorySelector(
          options: options,
          selected: _category,
          onSelected: (n) => setState(() => _category = n),
        ),
        const SizedBox(height: 16),
        label('Frequency'),
        FilterChipRow(
          labels: const ['Daily', 'Weekly', 'Monthly'],
          selectedIndex: _freqs.indexOf(_frequency),
          onSelected: (i) => setState(() => _frequency = _freqs[i]),
        ),
        const SizedBox(height: 8),
        label('Duration'),
        FilterChipRow(
          labels: _durationLabels,
          selectedIndex: _durations.indexOf(_duration),
          onSelected: (i) => setState(() => _duration = _durations[i]),
        ),
        if (_duration == 'custom') ...[
          const SizedBox(height: 8),
          AppTextField(
            label: 'Number of months',
            controller: _customMonthsCtrl,
            hint: 'e.g. 9',
            keyboardType: TextInputType.number,
          ),
        ],
        if (walletProvider.hasMany) ...[
          const SizedBox(height: 8),
          label('Wallet'),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () async {
              final picked = await showWalletPicker(context,
                  wallets: [
                    for (final w in walletProvider.wallets)
                      WalletOption(
                          id: w.id,
                          name: w.name,
                          iconKey: w.icon,
                          colorValue: w.color),
                  ],
                  selectedId: _walletId ?? walletProvider.defaultWallet.id);
              if (picked != null) setState(() => _walletId = picked);
            },
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Icon(Symbols.account_balance_wallet_rounded,
                      size: 18, color: colors.textSecondary),
                  const SizedBox(width: 8),
                  Text(
                      (walletProvider.byId(_walletId) ??
                              walletProvider.defaultWallet)
                          .name,
                      style: AppTypography.bodyLarge
                          .copyWith(fontSize: 14, color: colors.textPrimary)),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        label('Next due'),
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _startDate,
              firstDate: DateTime.now().subtract(const Duration(days: 365)),
              lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
            );
            if (picked != null) setState(() => _startDate = picked);
          },
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Icon(Symbols.calendar_today_rounded,
                    size: 18, color: colors.textSecondary),
                const SizedBox(width: 8),
                Text(DateFormat('d MMM yyyy').format(_startDate),
                    style: AppTypography.bodyLarge
                        .copyWith(fontSize: 14, color: colors.textPrimary)),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
            label: _isEdit ? 'Update' : 'Save',
            loading: _saving,
            onPressed: _saving ? null : _save),
      ],
    );
  }
}
