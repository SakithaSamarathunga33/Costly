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
import '../utils/friendly_error.dart';
import '../utils/money_input.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/inputs/app_switch.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/category_selector.dart';
import '../widgets/inputs/date_field.dart';
import '../widgets/inputs/filter_chip_row.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/money/money_text.dart';
import 'package:material_symbols_icons/symbols.dart';

class AddDebtForm extends StatefulWidget {
  final String userId;
  final String initialType;
  const AddDebtForm(
      {super.key, required this.userId, required this.initialType});

  @override
  State<AddDebtForm> createState() => AddDebtFormState();
}

class AddDebtFormState extends State<AddDebtForm> {
  final _nameCtrl = TextEditingController();
  final _personCtrl = TextEditingController();
  final _amountCtrl = moneyController();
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

class PaymentForm extends StatefulWidget {
  final DebtModel debt;
  final String symbol;
  const PaymentForm({super.key, required this.debt, required this.symbol});

  @override
  State<PaymentForm> createState() => PaymentFormState();
}

class PaymentFormState extends State<PaymentForm> {
  final _amountCtrl = moneyController();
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

class AddPayLaterForm extends StatefulWidget {
  final String userId;
  const AddPayLaterForm({super.key, required this.userId});

  @override
  State<AddPayLaterForm> createState() => AddPayLaterFormState();
}

class AddPayLaterFormState extends State<AddPayLaterForm> {
  final _nameCtrl = TextEditingController();
  final _amountCtrl = moneyController();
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
                  label: 'First installment paid at checkout',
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
