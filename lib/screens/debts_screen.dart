import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../providers/debt_provider.dart';
import '../models/debt_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/money_text.dart';
import '../widgets/progress/app_progress_bar.dart';
import 'package:material_symbols_icons/symbols.dart';

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  String _tab = 'owed_by_me';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DebtProvider>();
    final auth = context.watch<AuthProvider>();
    final symbol = auth.currencySymbol;
    final list = provider.debts.where((d) => d.debtType == _tab).toList();

    return AppScaffold(
      topBar: const AppTopBar.standard(title: 'Debts & Loans'),
      body: Stack(
        fit: StackFit.expand,
        children: [
          provider.isLoading && provider.debts.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.only(top: 6, bottom: 110),
                  children: [
                    _DebtHero(owedByMe: provider.totalOwedByMe, owedToMe: provider.totalOwedToMe, symbol: symbol),
                    const SizedBox(height: 16),
                    SegmentedToggle<String>(
                      options: const [SegmentOption('owed_by_me', 'Owed by me'), SegmentOption('owed_to_me', 'Owed to me')],
                      value: _tab,
                      onChanged: (v) => setState(() => _tab = v),
                    ),
                    const SizedBox(height: 16),
                    if (list.isEmpty)
                      EmptyState(
                        icon: Symbols.handshake_rounded,
                        title: 'No debts recorded',
                        subtitle: _tab == 'owed_by_me' ? 'Nothing you owe right now' : 'Nobody owes you right now',
                        actionLabel: 'Add debt',
                        onAction: () => _showAddSheet(context, auth.userId),
                      )
                    else
                      for (final debt in list)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _DebtCard(
                            debt: debt,
                            symbol: symbol,
                            onPayment: () => _showPaymentSheet(context, debt, symbol),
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
                              if (context.mounted) showTopToast(context, '${debt.name} deleted');
                            },
                          ),
                        ),
                  ],
                ),
          Positioned(
            right: 0,
            bottom: 24,
            child: AppFab(label: 'Add debt or loan', onPressed: () => _showAddSheet(context, auth.userId)),
          ),
        ],
      ),
    );
  }

  void _showAddSheet(BuildContext context, String userId) {
    showAppBottomSheet<void>(
      context,
      title: 'Add Debt or Loan',
      child: _AddDebtForm(userId: userId, initialType: _tab),
    );
  }

  void _showPaymentSheet(BuildContext context, DebtModel debt, String symbol) {
    showAppBottomSheet<void>(
      context,
      title: 'Record Payment',
      subtitle: '${debt.name} · ${AppMoneyFormat.currency(symbol, debt.remainingAmount)} remaining',
      child: _PaymentForm(debt: debt, symbol: symbol),
    );
  }
}

/// Net position card: what you are owed minus what you owe, with both totals.
class _DebtHero extends StatelessWidget {
  const _DebtHero({required this.owedByMe, required this.owedToMe, required this.symbol});

  final double owedByMe;
  final double owedToMe;
  final String symbol;

  Widget _tile(IconData icon, Color tint, String label, double amount) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(shape: BoxShape.circle, color: tint.withValues(alpha: 0.22)),
                child: Icon(icon, size: 16, color: tint),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: AppTypography.bodySmall.copyWith(color: Colors.white.withValues(alpha: 0.78))),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        AppMoneyFormat.currency(symbol, amount),
                        style: AppTypography.moneyStyle(MoneySize.body).copyWith(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final net = owedToMe - owedByMe;
    final caption = net == 0
        ? 'All square'
        : (net > 0 ? "You're owed more than you owe" : 'You owe more than you are owed');
    final sign = net > 0 ? '+' : (net < 0 ? '−' : '');
    return Semantics(
      container: true,
      label: 'Net position ${net < 0 ? 'minus ' : ''}${AppMoneyFormat.currency(symbol, net.abs())}. '
          'I owe ${AppMoneyFormat.currency(symbol, owedByMe)}, owed to me ${AppMoneyFormat.currency(symbol, owedToMe)}. $caption',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: colors.heroGradient,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          boxShadow: AppShadows.floating(Theme.of(context).brightness),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Net position', style: AppTypography.labelMedium.copyWith(color: Colors.white.withValues(alpha: 0.78))),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '$sign${AppMoneyFormat.currency(symbol, net.abs())}',
                style: AppTypography.displayMoney.copyWith(color: Colors.white),
              ),
            ),
            const SizedBox(height: 2),
            Text(caption, style: AppTypography.bodySmall.copyWith(color: Colors.white.withValues(alpha: 0.82))),
            const SizedBox(height: 16),
            Row(
              children: [
                _tile(Symbols.call_made_rounded, const Color(0xFFFCA5A5), 'I owe', owedByMe),
                const SizedBox(width: 10),
                _tile(Symbols.call_received_rounded, const Color(0xFF86EFAC), 'Owed to me', owedToMe),
              ],
            ),
          ],
        ),
      ),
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
    final parts = debt.person.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final settled = debt.isSettled;
    final due = debt.dueDate;
    final overdue = !settled && due != null && DateUtils.dateOnly(due).isBefore(DateUtils.dateOnly(DateTime.now()));
    final personLabel = '${debt.debtType == 'owed_by_me' ? 'To' : 'From'}: ${debt.person}';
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
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: colors.primaryContainer, shape: BoxShape.circle),
                  child: Text(_initials,
                      style: AppTypography.labelMedium.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: colors.primary)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(debt.name, style: AppTypography.labelLarge.copyWith(color: colors.textPrimary)),
                      const SizedBox(height: 2),
                      Text(personLabel, style: AppTypography.bodySmall.copyWith(color: colors.textSecondary)),
                    ],
                  ),
                ),
                if (overdue)
                  Container(
                    margin: const EdgeInsets.only(right: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: colors.dangerTint, borderRadius: BorderRadius.circular(999)),
                    child: Text('Overdue',
                        style: AppTypography.labelSmall.copyWith(letterSpacing: 0, color: colors.danger)),
                  ),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  icon: Icon(Symbols.more_vert_rounded, size: 21, color: colors.textDisabled),
                  color: colors.surface,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  onSelected: (v) {
                    if (v == 'delete') onDelete();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Symbols.delete_rounded, size: 20, color: colors.danger),
                          const SizedBox(width: 10),
                          Text('Delete', style: TextStyle(color: colors.danger, fontWeight: FontWeight.w600)),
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
                  TextSpan(text: AppMoneyFormat.currency(symbol, debt.paidAmount)),
                  TextSpan(
                    text: ' of ${AppMoneyFormat.currency(symbol, debt.totalAmount)}',
                    style: TextStyle(color: colors.textSecondary, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppProgressBar(value: debt.progressPercent / 100, color: settled ? colors.income : colors.primary, height: 8),
            if (debt.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(debt.notes,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(color: colors.textSecondary)),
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
                  PillButton(label: 'Record Payment', onPressed: onPayment)
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                    decoration: BoxDecoration(color: colors.incomeTint, borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Symbols.check_circle_rounded, size: 15, color: colors.income),
                        const SizedBox(width: 5),
                        Text('Paid off', style: AppTypography.labelSmall.copyWith(letterSpacing: 0, color: colors.income)),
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
          options: const [SegmentOption('owed_by_me', 'I owe'), SegmentOption('owed_to_me', 'Owed to me')],
          value: _debtType,
          onChanged: (v) => setState(() => _debtType = v),
        ),
        const SizedBox(height: 16),
        AppTextField(label: 'What is it for?', controller: _nameCtrl, hint: 'e.g. Bike loan'),
        const SizedBox(height: 16),
        AppTextField(
          label: _debtType == 'owed_by_me' ? 'Who do you owe?' : 'Who owes you?',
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
        Text('Due date', style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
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
                Icon(Symbols.calendar_today_rounded, size: 18, color: colors.textSecondary),
                const SizedBox(width: 8),
                Text(
                  _dueDate == null ? 'Optional' : DateFormat('d MMM yyyy').format(_dueDate!),
                  style: AppTypography.bodyLarge.copyWith(
                    fontSize: 14,
                    color: _dueDate == null ? colors.textSecondary : colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        AppTextField(label: 'Notes', controller: _notesCtrl, hint: 'Optional', maxLines: 2),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(label: 'Save', loading: _saving, onPressed: _saving ? null : _save),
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
            label: 'Pay remaining ${AppMoneyFormat.currency(widget.symbol, remaining)}',
            onPressed: () => setState(() =>
                _amountCtrl.text = remaining == remaining.roundToDouble() ? remaining.toStringAsFixed(0) : remaining.toString()),
          ),
        ),
        SizedBox(height: AppSpacing.xxl, child: Divider(color: colors.border, height: 1)),
        AppButton(label: 'Save', loading: _saving, onPressed: _saving ? null : _save),
      ],
    );
  }
}
