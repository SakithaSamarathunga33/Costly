import 'package:flutter/material.dart';
import '../../models/transaction_model.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/top_toast.dart';
import '../feedback/app_button.dart';
import '../feedback/confirm_dialog.dart';
import '../inputs/amount_input.dart';
import '../inputs/app_text_field.dart';
import '../inputs/category_editor_sheet.dart';
import '../inputs/category_selector.dart';
import '../inputs/date_field.dart';
import '../inputs/segmented_toggle.dart';
import '../layout/app_bottom_sheet.dart';
import '../money/money_text.dart';
import '../tag_input_field.dart';
import 'package:material_symbols_icons/symbols.dart';

class TransactionFormResult {
  const TransactionFormResult({
    required this.title,
    required this.amount,
    required this.type,
    required this.category,
    required this.date,
    required this.notes,
    required this.tags,
  });

  final String title;
  final double amount;
  final String type;
  final String category;
  final DateTime date;
  final String notes;
  final List<String> tags;
}

class TransactionForm extends StatefulWidget {
  const TransactionForm({
    super.key,
    required this.initialType,
    required this.submitLabel,
    required this.currencySymbol,
    required this.categoriesFor,
    required this.onCreateCategory,
    required this.onUpdateCategory,
    required this.onDeleteCategory,
    required this.onSubmit,
    this.allowTypeSwitch = false,
    this.initial,
    this.lastDate,
    this.initialCategory,
  });

  final String initialType;
  final String submitLabel;
  final String currencySymbol;
  final List<CategoryOption> Function(String type) categoriesFor;
  final Future<bool> Function(String type, CategoryEditorResult result) onCreateCategory;
  final Future<bool> Function(String type, CategoryOption option, CategoryEditorResult result) onUpdateCategory;
  final Future<bool> Function(String type, CategoryOption option) onDeleteCategory;
  final Future<bool> Function(TransactionFormResult result) onSubmit;
  final bool allowTypeSwitch;
  final TransactionModel? initial;
  final DateTime? lastDate;
  final String? initialCategory;

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  late String _type;
  late String _category;
  late DateTime _date;
  late List<String> _tags;
  late final String _snapshot;
  bool _saving = false;
  bool _notesOpen = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _title = TextEditingController(text: initial?.title ?? '');
    _amount = TextEditingController(
        text: initial == null
            ? ''
            : (initial.amount == initial.amount.roundToDouble()
                ? initial.amount.toStringAsFixed(0)
                : initial.amount.toStringAsFixed(2)));
    _notes = TextEditingController(text: initial?.notes ?? '');
    _type = widget.initialType;
    _date = initial?.date ?? DateTime.now();
    _tags = List.of(initial?.tags ?? const <String>[]);
    final options = widget.categoriesFor(_type);
    // Edit keeps the stored category even if it is not (yet) among the options.
    _category = initial != null
        ? initial.category
        : (widget.initialCategory != null && options.any((o) => o.name == widget.initialCategory)
            ? widget.initialCategory!
            : (options.isNotEmpty ? options.first.name : ''));
    _notesOpen = _notes.text.isNotEmpty;
    _snapshot = _snap();
    for (final c in [_title, _amount, _notes]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _snap() =>
      '${_title.text}|${_amount.text}|${_notes.text}|$_type|$_category|${_date.year}-${_date.month}-${_date.day}|${_tags.join(',')}';

  bool get _dirty => _snap() != _snapshot;

  String _firstCategory(String type) {
    final options = widget.categoriesFor(type);
    return options.isNotEmpty ? options.first.name : '';
  }

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty) {
      showTopToast(context, 'Please enter a title', isError: true);
      return;
    }
    final amount = double.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) {
      showTopToast(context, 'Please enter a valid amount', isError: true);
      return;
    }
    setState(() => _saving = true);
    var ok = false;
    try {
      ok = await widget.onSubmit(TransactionFormResult(
        title: _title.text.trim(),
        amount: amount,
        type: _type,
        category: _category,
        date: _date,
        notes: _notes.text.trim(),
        tags: List.of(_tags),
      ));
    } finally {
      // On success keep the button busy: the host pops the route and a
      // re-enabled button during the exit animation would allow a duplicate submit.
      if (mounted && !ok) setState(() => _saving = false);
    }
  }

  Future<void> _addCategory() async {
    final result = await showCategoryEditorSheet(context);
    if (result == null) return;
    final ok = await widget.onCreateCategory(_type, result);
    if (!mounted || !ok) return;
    setState(() => _category = result.name);
  }

  Future<void> _customCategoryActions(CategoryOption option) async {
    final action = await showAppBottomSheet<String>(
      context,
      title: option.name,
      child: Builder(
        builder: (ctx) => Column(
          children: [
            ListTile(
              leading: const Icon(Symbols.edit_rounded),
              title: const Text('Edit'),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            ListTile(
              leading: Icon(Symbols.delete_rounded, color: ctx.colors.danger),
              title: Text('Delete', style: TextStyle(color: ctx.colors.danger)),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'edit') await _editCategory(option);
    if (action == 'delete') await _deleteCategory(option);
  }

  Future<void> _editCategory(CategoryOption option) async {
    final result = await showCategoryEditorSheet(
      context,
      title: 'Edit Category',
      submitLabel: 'Save Category',
      initialName: option.name,
      initialIconKey: option.iconKey,
      initialColorValue: option.colorValue,
    );
    if (result == null || !mounted) return;
    final ok = await widget.onUpdateCategory(_type, option, result);
    if (!mounted) return;
    if (!ok) {
      showTopToast(context, 'Failed to update category', isError: true);
      return;
    }
    setState(() {
      if (_category == option.name) _category = result.name;
    });
    showTopToast(context, 'Category updated');
  }

  Future<void> _deleteCategory(CategoryOption option) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Category',
      message: 'Delete "${option.name}" and all expenses/income related to this category?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final ok = await widget.onDeleteCategory(_type, option);
    if (!mounted || !ok) return;
    setState(() {
      if (_category == option.name) _category = _firstCategory(_type);
    });
    showTopToast(context, '"${option.name}" category deleted');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final options = widget.categoriesFor(_type);
    final initial = widget.initial;
    final keepStored =
        initial != null && _type == initial.type && _category == initial.category;
    if (!keepStored && options.isNotEmpty && !options.any((o) => o.name == _category)) {
      _category = options.first.name;
    }
    final isIncome = _type == 'income';
    final lastDate = widget.lastDate ?? DateTime.now();
    final floor = DateTime(2020);
    final firstDate = _date.isBefore(floor) ? _date : floor;

    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Text(text, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
        );

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await showConfirmDialog(
          context,
          title: 'Discard changes?',
          message: 'You have unsaved changes that will be lost.',
          confirmLabel: 'Discard',
          destructive: true,
        );
        if (discard && context.mounted) Navigator.of(context).pop();
      },
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(top: 4, bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.allowTypeSwitch) ...[
                    SegmentedToggle<String>(
                      options: const [SegmentOption('expense', 'Expense'), SegmentOption('income', 'Income')],
                      value: _type,
                      onChanged: (v) => setState(() {
                        _type = v;
                        _category = _firstCategory(v);
                      }),
                    ),
                    const SizedBox(height: 18),
                  ],
                  AmountInput(
                    controller: _amount,
                    currencySymbol: widget.currencySymbol,
                    type: isIncome ? MoneyType.income : MoneyType.expense,
                  ),
                  const SizedBox(height: 18),
                  AppTextField(
                    label: 'Title',
                    controller: _title,
                    hint: isIncome ? 'e.g. Monthly Salary' : 'e.g. Grocery Shopping',
                  ),
                  const SizedBox(height: 18),
                  label('Category'),
                  CategorySelector(
                    options: options,
                    selected: _category,
                    onSelected: (n) => setState(() => _category = n),
                    onAddNew: _addCategory,
                    onLongPressCustom: _customCategoryActions,
                  ),
                  const SizedBox(height: 18),
                  DateField(
                    value: _date,
                    onChanged: (d) => setState(() => _date = d),
                    firstDate: firstDate,
                    lastDate: lastDate,
                  ),
                  const SizedBox(height: 18),
                  label('Tags'),
                  TagInputField(tags: _tags, onChanged: (t) => setState(() => _tags = t)),
                  const SizedBox(height: 14),
                  if (_notesOpen)
                    AppTextField(
                      label: 'Notes',
                      controller: _notes,
                      hint: 'Add additional details\u2026',
                      maxLines: 4,
                    )
                  else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _notesOpen = true),
                        child: SizedBox(
                          height: 48,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Symbols.add_rounded, size: 20, color: colors.primary),
                              const SizedBox(width: 8),
                              Text(
                                'Add note',
                                style: AppTypography.labelMedium.copyWith(fontSize: 14, fontWeight: FontWeight.w700, color: colors.primary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  AmountKeypad(controller: _amount),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 20),
            child: AppButton(
              label: widget.submitLabel,
              loading: _saving,
              muted: _amount.text.isEmpty,
              onPressed: _saving ? null : _submit,
            ),
          ),
        ],
      ),
    );
  }
}
