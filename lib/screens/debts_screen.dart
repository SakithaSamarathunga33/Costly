import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/profile_provider.dart';
import '../providers/category_provider.dart';
import '../providers/debt_provider.dart';
import '../providers/transaction_provider.dart';
import '../models/debt_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/friendly_error.dart';
import '../utils/attempt_write.dart';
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
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/money/money_text.dart';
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
    final auth = context.watch<ProfileProvider>();
    final symbol = auth.currencySymbol;
    final list = provider.debts
        .where((d) => _tab == 'paylater'
            ? d.isPayLater
            : d.debtType == _tab && !d.isPayLater)
        .toList();

    return AppScaffold(
      aurora: AuroraPageHeader(
        title: 'Debts & loans',
        // What the user still has to pay. Owed and owing are opposite
        // directions, so they are never summed; the card below shows both.
        // No figure until the debts are in: "0" would read as a real total.
        figure: provider.isLoading && provider.debts.isEmpty
            ? null
            : AppMoneyFormat.currency(symbol, provider.totalOwedByMe,
                decimalDigits: 0),
        figureCaption: 'to pay',
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          provider.isLoading && provider.debts.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.only(top: 6, bottom: 110),
                  children: [
                    _DebtSummary(
                      owe: provider.totalOwedByMe,
                      owed: provider.totalOwedToMe,
                      symbol: symbol,
                    ),
                    const SizedBox(height: 16),
                    SegmentedToggle<String>(
                      options: const [
                        SegmentOption('owed_by_me', 'Owed by me'),
                        SegmentOption('owed_to_me', 'Owed to me'),
                        SegmentOption('paylater', 'Pay later'),
                      ],
                      value: _tab,
                      filled: true,
                      onChanged: (v) => setState(() => _tab = v),
                    ),
                    const SizedBox(height: 18),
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
                          _ => 'Koko, Mintpay and Payzy purchases go here. '
                              'Costly is not affiliated with them.',
                        },
                        actionLabel:
                            _tab == 'paylater' ? 'Add plan' : 'Add debt',
                        onAction: () => _showAddSheet(context, auth.userId),
                      )
                    else
                      _GroupCard(children: [
                        for (final debt in list)
                          _DebtRow(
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
                              final deleted = await attemptWrite(
                                context,
                                () => provider.deleteDebt(debt.id),
                                failure: "Couldn't delete ${debt.name}",
                              );
                              if (deleted && context.mounted) {
                                showTopToast(context, '${debt.name} deleted');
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
    final symbol = context.read<ProfileProvider>().currencySymbol;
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

/// "I owe" and "Owed to me" side by side in one card. Each figure is named
/// by its word, so it reads without colour.
class _DebtSummary extends StatelessWidget {
  const _DebtSummary(
      {required this.owe, required this.owed, required this.symbol});

  final double owe;
  final double owed;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    // The word carries the direction; the money ink only repeats it.
    Widget figure(String label, double amount, Color tone) => Column(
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
                AppMoneyFormat.currency(symbol, amount, decimalDigits: 0),
                style: AppTypography.moneyStyle(MoneySize.headline)
                    .copyWith(fontSize: 20, color: tone),
              ),
            ),
          ],
        );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      child: Semantics(
        container: true,
        label: 'I owe ${MoneyText.spoken(MoneyType.neutral, owe, symbol)}, '
            'owed to me ${MoneyText.spoken(MoneyType.neutral, owed, symbol)}',
        excludeSemantics: true,
        child: IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: figure('I owe', owe, colors.expense),
              ),
              VerticalDivider(width: 28, thickness: 1, color: colors.border),
              Expanded(
                child: figure('Owed to me', owed, colors.income),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Short due date: the year only when it is not this one.
String _shortDate(DateTime d) =>
    DateFormat(d.year == DateTime.now().year ? 'd MMM' : 'd MMM yyyy')
        .format(d);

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
      // Ink of the rows' buttons paints here, above the card's fill.
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            for (final (i, row) in children.indexed) ...[
              if (i > 0)
                Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color: colors.border),
              row,
            ],
          ],
        ),
      ),
    );
  }
}

/// One debt or pay-later plan as a row of the group card.
class _DebtRow extends StatelessWidget {
  final DebtModel debt;
  final String symbol;
  final VoidCallback onPayment;
  final VoidCallback onDelete;

  const _DebtRow({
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
    final today = DateUtils.dateOnly(DateTime.now());
    final dueDay = due == null ? null : DateUtils.dateOnly(due);
    final overdue = !settled && dueDay != null && dueDay.isBefore(today);
    final dueSoon = !settled &&
        !overdue &&
        dueDay != null &&
        dueDay.difference(today).inDays <= 7;
    final amber = colors.isDark ? colors.gold : const Color(0xFFD97706);
    final personLabel = debt.isPayLater
        ? '${debt.person} · ${debt.paidInstallments} of ${debt.installments} paid'
        : '${debt.debtType == 'owed_by_me' ? 'To' : 'From'}: ${debt.person}';
    // Pay-later plans also say what the next installment costs.
    final nextPart = debt.isPayLater
        ? ' · ${AppMoneyFormat.currency(symbol, debt.nextInstallmentAmount)}'
        : '';
    // Every state carries an icon and a word, never colour alone.
    final (IconData dueIcon, Color dueTone, String dueText) = settled
        ? (Symbols.check_circle_rounded, colors.income, 'Paid off')
        : due == null
            ? (Symbols.event_busy_rounded, colors.textSecondary, 'No due date')
            : overdue
                ? (
                    Symbols.error_rounded,
                    colors.danger,
                    'Overdue since ${_shortDate(due)}$nextPart'
                  )
                : dueSoon
                    ? (
                        Symbols.schedule_rounded,
                        amber,
                        'Due soon · ${_shortDate(due)}$nextPart'
                      )
                    : (
                        Symbols.event_rounded,
                        colors.textSecondary,
                        '${debt.isPayLater ? 'Next' : 'Due'} ${_shortDate(due)}$nextPart'
                      );
    final numStyle = AppTypography.labelMedium.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: colors.textPrimary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final mutedSpan =
        TextStyle(color: colors.textSecondary, fontWeight: FontWeight.w500);
    final dueLine = Row(
      children: [
        Icon(dueIcon, size: 18, color: dueTone),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            dueText,
            style: AppTypography.labelMedium.copyWith(
              fontSize: 12,
              fontWeight: overdue || dueSoon || settled
                  ? FontWeight.w600
                  : FontWeight.w500,
              // Amber fails contrast as small text, so "Due soon" keeps the
              // foreground ink; the icon is amber.
              color: overdue
                  ? colors.danger
                  : settled
                      ? colors.income
                      : dueSoon
                          ? colors.textPrimary
                          : colors.textSecondary,
            ),
          ),
        ),
      ],
    );
    final action = settled
        ? null
        : PillButton(
            label: debt.isPayLater ? 'Mark paid' : 'Record Payment',
            icon: debt.isPayLater ? Symbols.check_rounded : Symbols.add_rounded,
            tone: colors.lavender,
            onPressed: onPayment,
          );
    // Large text: the action drops under the due line instead of squeezing it.
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 13;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 6, 14),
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
                    size: 44,
                  )
                else
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.lavender
                          .withValues(alpha: colors.isDark ? 0.16 : 0.10),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(_initials,
                        style: AppTypography.labelMedium.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: colors.lavender)),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(debt.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLarge.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary)),
                      const SizedBox(height: 2),
                      Text(personLabel,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall
                              .copyWith(color: colors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          AppMoneyFormat.currency(
                              symbol,
                              settled
                                  ? debt.totalAmount
                                  : debt.remainingAmount),
                          style: AppTypography.moneyStyle(MoneySize.title)
                              .copyWith(color: colors.textPrimary),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(settled ? 'paid' : 'left',
                          maxLines: 1,
                          style: AppTypography.bodySmall
                              .copyWith(color: colors.textSecondary)),
                    ],
                  ),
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
            Padding(
              // The card's right padding is slim for the menu button's own.
              padding: const EdgeInsets.only(right: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: numStyle,
                            children: [
                              TextSpan(text: 'Paid ', style: mutedSpan),
                              TextSpan(
                                  text: AppMoneyFormat.currency(
                                      symbol, debt.paidAmount)),
                              TextSpan(
                                text:
                                    ' of ${AppMoneyFormat.currency(symbol, debt.totalAmount)}',
                                style: mutedSpan,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('${debt.progressPercent.round()}%',
                          style: numStyle.copyWith(color: colors.lavender)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AppProgressBar(
                    value: debt.progressPercent / 100,
                    color: settled ? colors.income : colors.primary,
                  ),
                  if (debt.notes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(debt.notes,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall
                            .copyWith(color: colors.textSecondary)),
                  ],
                  Divider(height: 24, thickness: 1, color: colors.border),
                  if (stacked) ...[
                    dueLine,
                    if (action != null) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(fit: BoxFit.scaleDown, child: action),
                      ),
                    ],
                  ] else
                    Row(
                      children: [
                        Expanded(child: dueLine),
                        if (action != null) ...[
                          const SizedBox(width: 8),
                          action,
                        ],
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
          filled: true,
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
        // Styled like AppTextField: label inside a 64px rounded field.
        InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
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
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(
              color: colors.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Icon(Symbols.calendar_today_rounded,
                    size: 19, color: colors.textSecondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Due date',
                          style: AppTypography.bodySmall.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: colors.textSecondary)),
                      const SizedBox(height: 3),
                      Text(
                        _dueDate == null
                            ? 'Optional'
                            : DateFormat('d MMM yyyy').format(_dueDate!),
                        style: AppTypography.bodyLarge.copyWith(
                          fontSize: 15,
                          color: _dueDate == null
                              ? colors.textSecondary
                              : colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Symbols.expand_more_rounded,
                    size: 20, color: colors.textSecondary),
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
            label: 'Save',
            loading: _saving,
            trailingArrow: true,
            onPressed: _saving ? null : _save),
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
      final transactions = context.read<TransactionProvider>();
      final booked = await context
          .read<DebtProvider>()
          .payDebt(widget.debt, amount, widget.debt.userId, transactions);
      if (!mounted) return;
      if (!booked) {
        showTopToast(
            context, transactions.error ?? 'Could not record the payment',
            isError: true);
        return;
      }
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
          // Scales down rather than overflowing on a long amount.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: PillButton(
              label:
                  'Pay remaining ${AppMoneyFormat.currency(widget.symbol, remaining)}',
              icon: Symbols.done_all_rounded,
              tone: colors.lavender,
              onPressed: () => setState(() => _amountCtrl.text =
                  remaining == remaining.roundToDouble()
                      ? remaining.toStringAsFixed(0)
                      : remaining.toString()),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
            label: 'Save',
            loading: _saving,
            trailingArrow: true,
            onPressed: _saving ? null : _save),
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
    final symbol = context.watch<ProfileProvider>().currencySymbol;
    final options = context
        .watch<CategoryProvider>()
        .allExpenseCategories
        .map(CategoryOption.fromMap)
        .toList();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Text(t.toUpperCase(),
              style: AppTypography.labelSmall
                  .copyWith(fontSize: 11, color: colors.textSecondary)),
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
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Symbols.calendar_month_rounded,
                  size: 16, color: colors.lavender),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: AppMoneyFormat.currency(
                          symbol, (amount / _installments * 100).round() / 100),
                      style: AppTypography.moneyStyle(MoneySize.body)
                          .copyWith(fontSize: 13, color: colors.textPrimary),
                    ),
                    const TextSpan(text: ' a month'),
                  ]),
                  style: AppTypography.bodySmall
                      .copyWith(color: colors.textSecondary),
                ),
              ),
            ],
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
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          decoration: BoxDecoration(
            color: colors.surfaceVariant,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text('First installment paid at checkout',
                    style: AppTypography.bodyLarge
                        .copyWith(fontSize: 14, color: colors.textPrimary)),
              ),
              const SizedBox(width: 8),
              AppSwitch(
                  value: _paidFirst,
                  onChanged: (v) => setState(() => _paidFirst = v)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Symbols.notifications_rounded,
                size: 16, color: colors.lavender),
            const SizedBox(width: 8),
            Expanded(
              child: Text('You get a reminder 2 days before each payment.',
                  style: AppTypography.bodySmall
                      .copyWith(color: colors.textSecondary)),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
            label: 'Save',
            loading: _saving,
            trailingArrow: true,
            onPressed: _saving ? null : _save),
      ],
    );
  }
}
