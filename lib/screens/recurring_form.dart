import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/category_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../models/recurring_transaction_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/schedule_words.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/category_selector.dart';
import '../widgets/inputs/filter_chip_row.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/inputs/wallet_picker.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Opens the add / edit sheet, with Save pinned under the scrolling form.
Future<void> showRecurringSheet(BuildContext context,
    {required String userId, RecurringTransactionModel? existing}) {
  final form = GlobalKey<RecurringFormState>();
  return showAppBottomSheet<void>(
    context,
    title: existing != null ? 'Edit recurring' : 'Add recurring',
    action: _SaveButton(
        // Keeps its loading state when the sheet moves it (see showAppBottomSheet).
        key: GlobalKey(),
        label: existing != null ? 'Update' : 'Save',
        onSave: () => form.currentState!.save()),
    child: RecurringForm(key: form, userId: userId, existing: existing),
  );
}

class _SaveButton extends StatefulWidget {
  const _SaveButton({super.key, required this.label, required this.onSave});
  final String label;

  /// True once saved; the sheet is closing then, so the button stays off.
  final Future<bool> Function() onSave;

  @override
  State<_SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<_SaveButton> {
  bool _saving = false;

  Future<void> _tap() async {
    setState(() => _saving = true);
    final saved = await widget.onSave();
    if (mounted && !saved) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => AppButton(
      label: widget.label,
      loading: _saving,
      trailingArrow: true,
      onPressed: _saving ? null : _tap);
}

class RecurringForm extends StatefulWidget {
  final String userId;
  final RecurringTransactionModel? existing;
  const RecurringForm({super.key, required this.userId, this.existing});

  @override
  State<RecurringForm> createState() => RecurringFormState();
}

class RecurringFormState extends State<RecurringForm> {
  static const _durations = ['none', '3m', '6m', '12m', 'custom'];
  static const _durationLabels = [
    'No end',
    '3 months',
    '6 months',
    '12 months',
    'Custom',
  ];

  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  final TextEditingController _customMonthsCtrl = TextEditingController();
  late String _type;
  late String _category;
  late String _frequency;
  late String _duration; // one of [_durations]
  late DateTime _startDate;
  String? _walletId;

  /// Editing keeps the stored anchor day and end date until the user changes
  /// the due date or the duration: both are derived from values that have
  /// moved on since the template was made (the advanced `nextDueDate`).
  bool _dateTouched = false;
  bool _durationTouched = false;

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
    if (e?.endDate == null) {
      _duration = 'none';
    } else {
      final months =
          monthsCovering(_startDate, e!.endDate!, anchorDay: _monthlyAnchor);
      if (months == 3) {
        _duration = '3m';
      } else if (months == 6) {
        _duration = '6m';
      } else if (months == 12) {
        _duration = '12m';
      } else {
        _duration = 'custom';
        // None left once it has ended; the words under the chips say so.
        if (months > 0) _customMonthsCtrl.text = months.toString();
      }
    }
    // The listener also fires on focus and selection changes; only a real
    // edit of the number counts as changing the duration.
    var lastMonths = _customMonthsCtrl.text;
    _customMonthsCtrl.addListener(() {
      if (_customMonthsCtrl.text == lastMonths) return;
      lastMonths = _customMonthsCtrl.text;
      setState(() => _durationTouched = true);
    });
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

  /// The day of the month it is saved with (see
  /// [RecurringTransactionModel.anchorDay]). Only a payment that was already
  /// monthly has one worth keeping.
  int get _anchorDay => !_dateTouched && widget.existing?.frequency == 'monthly'
      ? widget.existing!.anchorDay
      : _startDate.day;

  /// Only monthly payments step by it.
  int? get _monthlyAnchor => _frequency == 'monthly' ? _anchorDay : null;

  bool get _keepsStoredEnd => _isEdit && !_dateTouched && !_durationTouched;

  /// The end date to save: the stored one while an edit leaves the due date
  /// and duration alone, otherwise worked out from them.
  DateTime? get _endDateToSave =>
      _keepsStoredEnd ? widget.existing!.endDate : _computedEndDate;

  /// 100 years: past it a date leaves the range a backup accepts.
  static const _maxMonths = 1200;

  /// The typed number of months, or 0 when it is not a usable one.
  int get _customMonths {
    final months = int.tryParse(_customMonthsCtrl.text.trim()) ?? 0;
    return months > 0 && months <= _maxMonths ? months : 0;
  }

  /// Custom is picked but holds no usable number yet.
  bool get _needsMonths =>
      _duration == 'custom' && !_keepsStoredEnd && _customMonths == 0;

  DateTime? get _computedEndDate {
    if (_duration == 'none') return null;
    final months = _duration == 'custom'
        ? _customMonths
        : int.parse(_duration.replaceAll('m', ''));
    return months == 0
        ? null
        : lastPaymentWithin(
            frequency: _frequency,
            from: _startDate,
            months: months,
            anchorDay: _monthlyAnchor);
  }

  /// Saves and closes the sheet; false when nothing was saved.
  Future<bool> save() async {
    final title = _titleCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (title.isEmpty || amount <= 0) {
      showTopToast(context, 'Enter a valid title and amount', isError: true);
      return false;
    }
    if (_needsMonths) {
      showTopToast(context, 'Enter a valid number of months', isError: true);
      return false;
    }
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
          anchorDay: _anchorDay,
          endDate: _endDateToSave,
          walletId: _walletId,
        );
        await provider.updateItem(updated);
        if (!mounted) return true;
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
          endDate: _endDateToSave,
          walletId: _walletId,
        );
        if (!mounted) return true;
        Navigator.pop(context);
        showTopToast(context, 'Recurring transaction added!');
      }
      return true;
    } catch (e) {
      if (mounted) showTopToast(context, 'Failed to save', isError: true);
      return false;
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
          options: const [
            SegmentOption('expense', 'Expense'),
            SegmentOption('income', 'Income'),
          ],
          filled: true,
          value: _type,
          height: 46,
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
            // OK on the same day is no change: it must not move a saved end.
            if (picked != null && !DateUtils.isSameDay(picked, _startDate)) {
              setState(() {
                _startDate = picked;
                _dateTouched = true;
              });
            }
          },
          child: _dropPill(context,
              icon: Symbols.calendar_today_rounded, text: dueLabel),
        ),
        const SizedBox(height: 20),
        label('Duration'),
        // Wraps, so no choice hides off the right edge.
        Wrap(
          spacing: 8,
          children: [
            for (final (i, d) in _durations.indexed)
              // The chip fills any width it is offered; this offers none.
              UnconstrainedBox(
                child: AppFilterChip(
                  label: _durationLabels[i],
                  selected: d == _duration,
                  onTap: () {
                    // A second tap is no change: it must not move a saved end,
                    // unless a new frequency has made that end out of date.
                    final saved = widget.existing?.frequency ?? _frequency;
                    if (d == _duration && _frequency == saved) return;
                    setState(() {
                      _duration = d;
                      _durationTouched = true;
                    });
                  },
                ),
              ),
          ],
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
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 8),
          child: Semantics(
            container: true,
            liveRegion: true,
            child: Text(
                _needsMonths
                    ? 'Enter the number of months'
                    : scheduleInWords(
                        frequency: _frequency,
                        from: _startDate,
                        end: _endDateToSave),
                style: AppTypography.bodyMedium
                    .copyWith(color: colors.textSecondary)),
          ),
        ),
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
      ],
    );
  }
}
