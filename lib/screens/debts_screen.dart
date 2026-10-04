import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../providers/category_provider.dart';
import '../providers/debt_provider.dart';
import '../providers/transaction_provider.dart';
import '../models/debt_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/friendly_error.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/inputs/app_switch.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/category_selector.dart';
import '../widgets/inputs/date_field.dart';
import '../widgets/inputs/filter_chip_row.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/stat_card.dart';
import '../widgets/progress/app_progress_bar.dart';
import 'package:material_symbols_icons/symbols.dart';

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key, this.initialTab = 'owed_by_me'});

  /// 'owed_by_me', 'owed_to_me' or 'paylater'.
  final String initialTab;

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  late String _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DebtProvider>();
    final auth = context.watch<AuthProvider>();
    final symbol = auth.currencySymbol;
    final list = provider.debts
        .where((d) => _tab == 'paylater'
            ? d.isPayLater
            : d.debtType == _tab && !d.isPayLater)
        .toList();

    return AppScaffold(
      topBar: const AppTopBar.standard(title: 'Debts & loans'),
      body: Stack(
        fit: StackFit.expand,
        children: [
          provider.isLoading && provider.debts.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.only(top: 6, bottom: 110),
                  children: [
                    // IntrinsicHeight, not CrossAxisAlignment.stretch: the row
                    // lives in a ListView, so stretching would ask for an
                    // infinite height.
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: StatCard(
                              label: 'I owe',
                              amount: provider.totalOwedByMe,
                              currencySymbol: symbol,
                              tone: context.colors.expense,
                              icon: Symbols.call_made_rounded,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: StatCard(
                              label: 'Owed to me',
                              amount: provider.totalOwedToMe,
                              currencySymbol: symbol,
                              tone: context.colors.income,
                              icon: Symbols.call_received_rounded,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SegmentedToggle<String>(
                      options: const [
                        SegmentOption('owed_by_me', 'Owed by me'),
                        SegmentOption('owed_to_me', 'Owed to me'),
                        SegmentOption('paylater', 'Pay later'),
                      ],
                      value: _tab,
                      onChanged: (v) => setState(() => _tab = v),
                    ),
                    const SizedBox(height: 16),
                    if (list.isEmpty)
                      EmptyState(
                        icon: _tab == 'paylater'
                            ? Symbols.credit_card_rounded
                            : Symbols.handshake_rounded,
                        title: _tab == 'paylater'
                            ? 'No pay-later plans.'
                            : 'No debts recorded.',
                        subtitle: switch (_tab) {
                          'owed_by_me' => 'Nothing you owe right now',
                          'owed_to_me' => 'Nobody owes you right now',
                          _ => 'Koko, Mintpay and Payzy purchases go here',
                        },
                        actionLabel:
                            _tab == 'paylater' ? 'Add plan' : 'Add debt',
                        onAction: () => _showAddSheet(context, auth.userId),
                      )
                    else
                      for (final debt in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _DebtCard(
                            debt: debt,
                            symbol: symbol,
                            onPayment: () => debt.isPayLater
                                ? _payInstallment(context, debt, auth.userId)
                                : _showPaymentSheet(context, debt, symbol),
                            onDelete: () async {
                              final ok = await showConfirmDialog(
                                context,
                                title: 'Delete "${debt.name}"?',
                                message: "This can't be undone.",
                                confirmLabel: 'Delete',
                                destructive: true,
                              );
                              if (!ok || !context.mounted) return;
                              await provider.deleteDebt(debt.id);
                              if (context.mounted) {
                                showTopToast(context, '${debt.name} deleted');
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
                label: _tab == 'paylater'
                    ? 'Add pay-later plan'
                    : 'Add debt or loan',
                onPressed: () => _showAddSheet(context, auth.userId)),
          ),
        ],
      ),
    );
  }

  void _showAddSheet(BuildContext context, String userId) {
    if (_tab == 'paylater') {
      showAppBottomSheet<void>(
        context,
        title: 'Add pay-later plan',
        subtitle: 'Each installment is booked as an expense when marked paid',
        child: _AddPayLaterForm(userId: userId),
      );
      return;
    }
    showAppBottomSheet<void>(
      context,
      title: 'Add debt or loan',
      child: _AddDebtForm(userId: userId, initialType: _tab),
    );
  }

  Future<void> _payInstallment(
      BuildContext context, DebtModel debt, String userId) async {
    final n = debt.paidInstallments + 1;
    final symbol = context.read<AuthProvider>().currencySymbol;
    final ok = await showConfirmDialog(
      context,
      title: 'Mark installment $n of ${debt.installments} paid?',
      message:
          'Adds a ${AppMoneyFormat.currency(symbol, debt.nextInstallmentAmount)} ${debt.category} expense dated today.',
      confirmLabel: 'Mark paid',
    );
    if (!ok || !context.mounted) return;
    final booked = await bookInstallment(context, debt, userId);
    if (booked && context.mounted) {
      showTopToast(context, 'Installment $n paid');
    }
  }

  void _showPaymentSheet(BuildContext context, DebtModel debt, String symbol) {
    showAppBottomSheet<void>(
      context,
      title: 'Record payment',
      subtitle:
          '${debt.name} · ${AppMoneyFormat.currency(symbol, debt.remainingAmount)} remaining',
      child: _PaymentForm(debt: debt, symbol: symbol),
    );
  }
}

class _DebtCard extends StatelessWidget {
  final DebtModel debt;
  final String symbol;
  final VoidCallback onPayment;
  final VoidCallback onDelete;

  const _DebtCard({
    required this.debt,
    required this.symbol,
    required this.onPayment,
    required this.onDelete,
  });

  String get _initials {
    final parts = debt.person
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final settled = debt.isSettled;
    final due = debt.nextDue;
    final overdue = !settled &&
        due != null &&
        DateUtils.dateOnly(due).isBefore(DateUtils.dateOnly(DateTime.now()));
    final personLabel = debt.isPayLater
        ? '${debt.person} · ${debt.paidInstallments} of ${debt.installments} paid'
        : '${debt.debtType == 'owed_by_me' ? 'To' : 'From'}: ${debt.person}';
    final dueText = settled
        ? 'Paid off'
        : due == null
            ? 'No due date'
            : '${overdue ? 'Overdue since' : 'Due'} ${DateFormat('d MMM yyyy').format(due)}';
    final numStyle = AppTypography.labelMedium.copyWith(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: colors.textPrimary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return AppCard(
      padding: const EdgeInsets.all(17),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (payLaterProvider(debt.person) case final p?)
                  CategoryIcon(
                    icon: getCategoryIcon(p['icon'] as String),
                    color: Color(p['color'] as int),
                    logoAsset: p['logo'] as String?,
                    size: 42,
                  )
                else
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        gradient: colors.pillGradient, shape: BoxShape.circle),
                    child: Text(_initials,
                        style: AppTypography.labelMedium.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white)),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(debt.name,
                          style: AppTypography.labelLarge
                              .copyWith(color: colors.textPrimary)),
                      const SizedBox(height: 2),
                      Text(personLabel,
                          style: AppTypography.bodySmall
                              .copyWith(color: colors.textSecondary)),
                    ],
                  ),
                ),
                if (overdue)
                  Container(
                    margin: const EdgeInsets.only(right: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                        color: colors.dangerTint,
                        borderRadius: BorderRadius.circular(999)),
                    child: Text('Overdue',
                        style: AppTypography.bodySmall.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.danger)),
                  ),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  icon: Icon(Symbols.more_vert_rounded,
                      size: 20, color: colors.textSecondary),
                  color: colors.surface,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      side: BorderSide(color: colors.border)),
                  onSelected: (v) {
                    if (v == 'delete') onDelete();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Symbols.delete_rounded,
                              size: 20, color: colors.danger),
                          const SizedBox(width: 10),
                          Text('Delete',
                              style: TextStyle(color: colors.danger)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(
                style: numStyle,
                children: [
                  TextSpan(
                      text: AppMoneyFormat.currency(symbol, debt.paidAmount)),
                  TextSpan(
                    text:
                        ' of ${AppMoneyFormat.currency(symbol, debt.totalAmount)}',
                    style: TextStyle(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppProgressBar(
              value: debt.progressPercent / 100,
              color: settled ? colors.income : colors.primary,
              gradient: settled ? null : colors.pillGradient,
            ),
            if (debt.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(debt.notes,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall
                      .copyWith(color: colors.textSecondary)),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    dueText,
                    style: AppTypography.labelMedium.copyWith(
                      fontSize: 12,
                      color: overdue ? colors.danger : colors.textSecondary,
                    ),
                  ),
                ),
                if (!settled)
                  PillButton(
                      label: debt.isPayLater ? 'Mark paid' : 'Record Payment',
                      onPressed: onPayment)
                else
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(
                        color: colors.incomeTint,
                        borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Symbols.check_circle_rounded,
                            size: 15, color: colors.income),
                        const SizedBox(width: 5),
                        Text('Paid off',
                            style: AppTypography.labelSmall.copyWith(
                                letterSpacing: 0, color: colors.income)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AddDebtForm extends StatefulWidget {
  final String userId;
  final String initialType;
  const _AddDebtForm({required this.userId, required this.initialType});

  @override
  State<_AddDebtForm> createState() => _AddDebtFormState();
}

class _AddDebtFormState extends State<_AddDebtForm> {
  final _nameCtrl = TextEditingController();
  final _personCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  late String _debtType = widget.initialType;
  DateTime? _dueDate;
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _personCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final person = _personCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (name.isEmpty || person.isEmpty || amount <= 0) {
      showTopToast(context, 'Fill in all required fields', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<DebtProvider>().addDebt(
            userId: widget.userId,
            name: name,
            person: person,
            totalAmount: amount,
            debtType: _debtType,
            dueDate: _dueDate,
            notes: _notesCtrl.text.trim(),
          );
      if (!mounted) return;
      Navigator.pop(context);
      showTopToast(context, 'Debt recorded!');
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedToggle<String>(
          options: const [
            SegmentOption('owed_by_me', 'I owe'),
            SegmentOption('owed_to_me', 'Owed to me')
          ],
          value: _debtType,
          onChanged: (v) => setState(() => _debtType = v),
        ),
        const SizedBox(height: 16),
        AppTextField(
            label: 'What is it for?',
            controller: _nameCtrl,
            hint: 'e.g. Bike loan'),
        const SizedBox(height: 16),
        AppTextField(
          label:
              _debtType == 'owed_by_me' ? 'Who do you owe?' : 'Who owes you?',
          controller: _personCtrl,
          hint: 'Name',
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Total amount',
          controller: _amountCtrl,
          hint: '0',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 16),
        Text('Due date',
            style: AppTypography.labelMedium
                .copyWith(color: colors.textSecondary)),
        const SizedBox(height: 7),
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime.now().add(const Duration(days: 30)),
              firstDate: DateTime.now().subtract(const Duration(days: 365)),
              lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
            );
            if (picked != null) setState(() => _dueDate = picked);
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
                Text(
                  _dueDate == null
                      ? 'Optional'
                      : DateFormat('d MMM yyyy').format(_dueDate!),
                  style: AppTypography.bodyLarge.copyWith(
                    fontSize: 14,
                    color: _dueDate == null
                        ? colors.textSecondary
                        : colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        AppTextField(
            label: 'Notes',
            controller: _notesCtrl,
            hint: 'Optional',
            maxLines: 2),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
            label: 'Save', loading: _saving, onPressed: _saving ? null : _save),
      ],
    );
  }
}

class _PaymentForm extends StatefulWidget {
  final DebtModel debt;
  final String symbol;
  const _PaymentForm({required this.debt, required this.symbol});

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  final _amountCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) {
      showTopToast(context, 'Enter a valid amount', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<DebtProvider>().recordPayment(widget.debt.id, amount);
      if (!mounted) return;
      Navigator.pop(context);
      showTopToast(context, 'Payment recorded!');
    } catch (e) {
      if (!mounted) return;
      showTopToast(context, 'Failed to record', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final remaining = widget.debt.remainingAmount;
    return Column(
      children: [
        AppTextField(
          label: 'Amount',
          controller: _amountCtrl,
          hint: '0',
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: PillButton(
            label:
                'Pay remaining ${AppMoneyFormat.currency(widget.symbol, remaining)}',
            onPressed: () => setState(() => _amountCtrl.text =
                remaining == remaining.roundToDouble()
                    ? remaining.toStringAsFixed(0)
                    : remaining.toString()),
          ),
        ),
        SizedBox(
            height: AppSpacing.xxl,
            child: Divider(color: colors.border, height: 1)),
        AppButton(
            label: 'Save', loading: _saving, onPressed: _saving ? null : _save),
      ],
    );
  }
}

/// Books one installment (see [DebtProvider.bookInstallment]). Shared by the
/// card and the add form. False, after an error toast, when nothing was booked.
Future<bool> bookInstallment(
    BuildContext context, DebtModel debt, String userId) async {
  // Read before the first await: the context may be gone afterwards.
  final debts = context.read<DebtProvider>();
  final transactions = context.read<TransactionProvider>();
  try {
    if (await debts.bookInstallment(debt, userId, transactions)) return true;
    if (context.mounted) {
      showTopToast(
          context, transactions.error ?? 'Could not add the installment',
          isError: true);
    }
  } catch (e) {
    if (context.mounted) {
      showTopToast(context, friendlyError(e, 'Could not record the payment'),
          isError: true);
    }
  }
  return false;
}

class _AddPayLaterForm extends StatefulWidget {
  final String userId;
  const _AddPayLaterForm({required this.userId});

  @override
  State<_AddPayLaterForm> createState() => _AddPayLaterFormState();
}

class _AddPayLaterFormState extends State<_AddPayLaterForm> {
  final _nameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  String _provider = kPayLaterProviders.first['name'] as String;
  int _installments = 3;
  DateTime _purchaseDate = DateUtils.dateOnly(DateTime.now());
  String _category = 'Shopping';
  bool _paidFirst = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amountCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (name.isEmpty || amount <= 0) {
      showTopToast(context, 'Fill in all required fields', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final plan = await context.read<DebtProvider>().addDebt(
            userId: widget.userId,
            name: name,
            person: _provider,
            totalAmount: amount,
            debtType: 'owed_by_me',
            installments: _installments,
            purchaseDate: _purchaseDate,
            category: _category,
          );
      var booked = true;
      if (_paidFirst && mounted) {
        booked = await bookInstallment(context, plan, widget.userId);
      }
      if (!mounted) return;
      // The plan is saved either way; a failed first installment already
      // showed its own error, so only a clean save gets the success toast.
      Navigator.pop(context);
      if (booked) showTopToast(context, 'Plan added');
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
    final symbol = context.watch<AuthProvider>().currencySymbol;
    final options = context
        .watch<CategoryProvider>()
        .allExpenseCategories
        .map(CategoryOption.fromMap)
        .toList();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Text(t,
              style: AppTypography.labelMedium
                  .copyWith(color: colors.textSecondary)),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        label('Provider'),
        CategorySelector(
          options: kPayLaterProviders.map(CategoryOption.fromMap).toList(),
          selected: _provider,
          onSelected: (n) => setState(() => _provider = n),
        ),
        const SizedBox(height: 16),
        AppTextField(
            label: 'What did you buy?',
            controller: _nameCtrl,
            hint: 'e.g. Running shoes'),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Total amount',
          controller: _amountCtrl,
          hint: '0',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 16),
        label('Installments'),
        FilterChipRow(
          labels: const ['3 months', '4 months'],
          selectedIndex: _installments - 3,
          onSelected: (i) => setState(() => _installments = i + 3),
        ),
        if (amount > 0) ...[
          const SizedBox(height: 8),
          Text(
            '${AppMoneyFormat.currency(symbol, (amount / _installments * 100).round() / 100)} a month',
            style:
                AppTypography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ],
        const SizedBox(height: 16),
        label('Purchase date'),
        DateField(
          value: _purchaseDate,
          firstDate: DateTime.now().subtract(const Duration(days: 365)),
          lastDate: DateTime.now(),
          onChanged: (d) =>
              setState(() => _purchaseDate = DateUtils.dateOnly(d)),
        ),
        const SizedBox(height: 16),
        label('Category'),
        CategorySelector(
          options: options,
          selected: _category,
          onSelected: (n) => setState(() => _category = n),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text('First installment paid at checkout',
                  style: AppTypography.bodyLarge
                      .copyWith(fontSize: 14, color: colors.textPrimary)),
            ),
            AppSwitch(
                value: _paidFirst,
                onChanged: (v) => setState(() => _paidFirst = v)),
          ],
        ),
        const SizedBox(height: 8),
        Text('You get a reminder 2 days before each payment.',
            style:
                AppTypography.bodySmall.copyWith(color: colors.textSecondary)),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
            label: 'Save', loading: _saving, onPressed: _saving ? null : _save),
      ],
    );
  }
}
