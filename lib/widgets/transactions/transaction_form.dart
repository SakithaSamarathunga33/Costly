import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/transaction_model.dart';
import '../../utils/split.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'package:intl/intl.dart';
import '../../utils/top_toast.dart';
import '../feedback/app_button.dart';
import '../feedback/confirm_dialog.dart';
import '../inputs/amount_input.dart';
import '../inputs/app_text_field.dart';
import '../inputs/category_editor_sheet.dart';
import '../inputs/category_selector.dart';
import '../inputs/date_field.dart';
import '../inputs/wallet_picker.dart';
import '../inputs/segmented_toggle.dart';
import '../layout/app_bottom_sheet.dart';
import '../money/money_text.dart';
import '../tag_input_field.dart';
import 'split_editor.dart';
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
    this.receiptFile,
    this.receiptUrl,
    this.split,
    this.walletId,
  });

  final String title;
  final double amount;
  final String type;
  final String category;
  final DateTime date;
  final String notes;
  final List<String> tags;

  /// A newly picked receipt photo, uploaded by the host on save.
  final XFile? receiptFile;

  /// The existing receipt link that is kept; null when there is none or the
  /// user removed it.
  final String? receiptUrl;

  /// Parts of a split bill (new expenses only); null for an ordinary save.
  final List<SplitPart>? split;

  /// Wallet the money moves through; null only when the host had none.
  final String? walletId;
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
    this.receiptsEnabled = false,
    this.pickReceipt,
    this.wallets = const [],
    this.initialWalletId,
  });

  final String initialType;
  final String submitLabel;
  final String currencySymbol;
  final List<CategoryOption> Function(String type) categoriesFor;
  final Future<bool> Function(String type, CategoryEditorResult result)
      onCreateCategory;
  final Future<bool> Function(
          String type, CategoryOption option, CategoryEditorResult result)
      onUpdateCategory;
  final Future<bool> Function(String type, CategoryOption option)
      onDeleteCategory;
  final Future<bool> Function(TransactionFormResult result) onSubmit;
  final bool allowTypeSwitch;
  final TransactionModel? initial;
  final DateTime? lastDate;
  final String? initialCategory;

  /// Shows the Receipt pill. False when the build has no Cloudinary settings.
  final bool receiptsEnabled;
  final Future<XFile?> Function(ImageSource source)? pickReceipt;

  /// The account's wallets. The Wallet pill appears only with more than one.
  final List<WalletOption> wallets;

  /// Stored wallet when editing, else the last used or the default one.
  final String? initialWalletId;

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
  late String _snapshot;
  bool _saving = false;
  bool _notesOpen = false;
  bool _tagsOpen = false;
  XFile? _receiptFile;
  String? _receiptUrl;
  bool _splitting = false;
  List<SplitPart> _parts = const [];
  String? _walletId;
  bool _walletTouched = false;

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
    _receiptUrl = initial?.receiptUrl;
    _walletId = widget.initialWalletId;
    final options = widget.categoriesFor(_type);
    // Edit keeps the stored category even if it is not (yet) among the options.
    _category = initial != null
        ? initial.category
        : (widget.initialCategory != null &&
                options.any((o) => o.name == widget.initialCategory)
            ? widget.initialCategory!
            : (options.isNotEmpty ? options.first.name : ''));
    _notesOpen = _notes.text.isNotEmpty;
    _tagsOpen = _tags.isNotEmpty;
    _snapshot = _snap();
    for (final c in [_title, _amount, _notes]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void didUpdateWidget(covariant TransactionForm old) {
    super.didUpdateWidget(old);
    // The host learns the last-used wallet from disk after its first build.
    if (old.initialWalletId != widget.initialWalletId && !_walletTouched) {
      _walletId = widget.initialWalletId;
      // Not a user change: an untouched sheet must still close without
      // asking to discard.
      _snapshot = _snap();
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
      '${_title.text}|${_amount.text}|${_notes.text}|$_type|$_category|${_date.year}-${_date.month}-${_date.day}|${_tags.join(',')}|${_receiptFile?.name}|$_receiptUrl|$_splitting|$_walletId';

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
    if (_splitting && !splitIsValid(amount, _parts)) {
      showTopToast(context, 'Split parts must add up to the total',
          isError: true);
      return;
    }
    setState(() => _saving = true);
    var ok = false;
    try {
      ok = await widget.onSubmit(TransactionFormResult(
        title: _title.text.trim(),
        amount: amount,
        type: _type,
        category: _splitting ? _parts.first.category : _category,
        date: _date,
        notes: _notes.text.trim(),
        tags: List.of(_tags),
        receiptFile: _receiptFile,
        receiptUrl: _receiptUrl,
        split: _splitting ? List.of(_parts) : null,
        walletId: _walletId,
      ));
    } finally {
      // On success keep the button busy: the host pops the route and a
      // re-enabled button during the exit animation would allow a duplicate submit.
      if (mounted && !ok) setState(() => _saving = false);
    }
  }

  bool get _canSplit => _type == 'expense' && widget.initial == null;
  bool get _showWallet => widget.wallets.length > 1;

  String get _walletName {
    for (final w in widget.wallets) {
      if (w.id == _walletId) return w.name;
    }
    return 'Wallet';
  }

  Future<void> _pickWallet() async {
    final picked = await showWalletPicker(context,
        wallets: widget.wallets, selectedId: _walletId);
    if (picked == null || !mounted) return;
    setState(() {
      _walletId = picked;
      _walletTouched = true;
    });
  }

  bool get _hasReceipt => _receiptFile != null || _receiptUrl != null;

  /// Take, choose, view or remove the receipt photo.
  Future<void> _receiptActions() async {
    final action = await showAppBottomSheet<String>(
      context,
      title: 'Receipt',
      child: Builder(builder: (ctx) {
        final colors = ctx.colors;
        Widget row(IconData icon, String label, String value, Color ink) =>
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: () => Navigator.of(ctx).pop(value),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(children: [
                  Icon(icon, size: 20, color: ink),
                  const SizedBox(width: 14),
                  Text(label,
                      style: AppTypography.labelLarge
                          .copyWith(fontWeight: FontWeight.w500, color: ink)),
                ]),
              ),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row(Symbols.photo_camera_rounded, 'Take photo', 'camera',
                colors.textPrimary),
            row(Symbols.photo_library_rounded, 'Choose from gallery', 'gallery',
                colors.textPrimary),
            if (_hasReceipt) ...[
              row(Symbols.visibility_rounded, 'View', 'view',
                  colors.textPrimary),
              row(Symbols.delete_rounded, 'Remove', 'remove', colors.danger),
            ],
            const SizedBox(height: AppSpacing.sm),
          ],
        );
      }),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'camera' || 'gallery':
        final file = await widget.pickReceipt?.call(
            action == 'camera' ? ImageSource.camera : ImageSource.gallery);
        if (file != null && mounted) setState(() => _receiptFile = file);
      case 'view':
        await _viewReceipt();
      case 'remove':
        setState(() {
          _receiptFile = null;
          _receiptUrl = null;
        });
    }
  }

  Future<void> _viewReceipt() async {
    final file = _receiptFile;
    final image = file != null
        ? Image.memory(await file.readAsBytes())
        : Image.network(_receiptUrl!);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: InteractiveViewer(maxScale: 5, child: Center(child: image)),
      ),
    ));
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
        builder: (ctx) {
          final colors = ctx.colors;
          Widget row(IconData icon, String label, String value, Color ink) =>
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                onTap: () => Navigator.of(ctx).pop(value),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: colors.surfaceVariant,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(icon, size: 17, color: ink),
                      ),
                      const SizedBox(width: 14),
                      Text(label,
                          style: AppTypography.labelLarge.copyWith(
                              fontWeight: FontWeight.w500, color: ink)),
                    ],
                  ),
                ),
              );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row(Symbols.edit_rounded, 'Edit', 'edit', colors.textPrimary),
              row(Symbols.delete_rounded, 'Delete', 'delete', colors.danger),
              const SizedBox(height: AppSpacing.sm),
            ],
          );
        },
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
      title: 'Delete category',
      message:
          'Delete "${option.name}" and all expenses/income related to this category?',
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
    final keepStored = initial != null &&
        _type == initial.type &&
        _category == initial.category;
    if (!keepStored &&
        options.isNotEmpty &&
        !options.any((o) => o.name == _category)) {
      _category = options.first.name;
    }
    final isIncome = _type == 'income';
    final lastDate = widget.lastDate ?? DateTime.now();
    final floor = DateTime(2020);
    final firstDate = _date.isBefore(floor) ? _date : floor;
    final now = DateTime.now();
    final dateLabel = DateUtils.isSameDay(_date, now)
        ? 'Today'
        : DateUtils.isSameDay(_date, now.subtract(const Duration(days: 1)))
            ? 'Yesterday'
            : DateFormat('d MMM').format(_date);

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
              padding: const EdgeInsets.only(top: 10, bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.allowTypeSwitch) ...[
                    SegmentedToggle<String>(
                      options: [
                        SegmentOption('expense', 'Expense',
                            icon: Symbols.north_east_rounded,
                            iconColor: colors.expense),
                        SegmentOption('income', 'Income',
                            icon: Symbols.south_west_rounded,
                            iconColor: colors.income),
                      ],
                      value: _type,
                      onChanged: (v) => setState(() {
                        _type = v;
                        _category = _firstCategory(v);
                        // Only expenses split.
                        _splitting = false;
                      }),
                    ),
                    const SizedBox(height: 10),
                  ],
                  AmountInput(
                    controller: _amount,
                    currencySymbol: widget.currencySymbol,
                    type: isIncome ? MoneyType.income : MoneyType.expense,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'Title',
                    controller: _title,
                    hint: isIncome
                        ? 'e.g. Monthly salary'
                        : 'e.g. Grocery shopping',
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('CATEGORY',
                          style: AppTypography.labelSmall.copyWith(
                              letterSpacing: 1.2, color: colors.textSecondary)),
                      Semantics(
                        button: true,
                        label: 'Manage categories',
                        excludeSemantics: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _addCategory,
                          child: Text('Manage',
                              style: AppTypography.labelMedium
                                  .copyWith(color: colors.lavender)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Negative margin lets the strip bleed to the sheet edges.
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 0),
                    child: _splitting
                        ? SplitEditor(
                            total: double.tryParse(_amount.text.trim()) ?? 0,
                            options: options,
                            currencySymbol: widget.currencySymbol,
                            onChanged: (p) => _parts = p,
                          )
                        : CategorySelector(
                            options: options,
                            selected: _category,
                            onSelected: (n) => setState(() => _category = n),
                            onAddNew: _addCategory,
                            onLongPressCustom: _customCategoryActions,
                          ),
                  ),
                  const SizedBox(height: 14),
                  // Detail pills: date, note, tags. Each expands in place.
                  Row(
                    children: [
                      DetailPill(
                        icon: Symbols.calendar_today_rounded,
                        label: dateLabel,
                        active: true,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _date.isAfter(lastDate)
                                ? lastDate
                                : (_date.isBefore(firstDate)
                                    ? firstDate
                                    : _date),
                            firstDate: firstDate,
                            lastDate: lastDate,
                          );
                          if (picked != null) setState(() => _date = picked);
                        },
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DetailPill(
                          icon: Symbols.notes_rounded,
                          label: _notes.text.isEmpty ? 'Add a note' : 'Note',
                          active: _notes.text.isNotEmpty,
                          onTap: () => setState(() => _notesOpen = !_notesOpen),
                        ),
                      ),
                      const SizedBox(width: 8),
                      DetailPill(
                        icon: Symbols.sell_rounded,
                        label: _tags.isEmpty ? 'Tags' : '${_tags.length}',
                        active: _tags.isNotEmpty,
                        onTap: () => setState(() => _tagsOpen = !_tagsOpen),
                      ),
                    ],
                  ),
                  if (_showWallet || widget.receiptsEnabled || _canSplit) ...[
                    const SizedBox(height: 8),
                    // Second row so the pills never crowd a 360px phone.
                    Row(
                      children: [
                        for (final (i, pill) in <Widget>[
                          if (_showWallet)
                            DetailPill(
                              icon: Symbols.account_balance_wallet_rounded,
                              label: _walletName,
                              active: true,
                              onTap: _pickWallet,
                            ),
                          if (widget.receiptsEnabled)
                            DetailPill(
                              icon: Symbols.receipt_long_rounded,
                              label: 'Receipt',
                              active: _hasReceipt,
                              onTap: _receiptActions,
                            ),
                          if (_canSplit)
                            DetailPill(
                              icon: Symbols.call_split_rounded,
                              label: 'Split',
                              active: _splitting,
                              onTap: () =>
                                  setState(() => _splitting = !_splitting),
                            ),
                        ].indexed) ...[
                          if (i > 0) const SizedBox(width: 8),
                          pill,
                        ],
                      ],
                    ),
                  ],
                  if (_notesOpen) ...[
                    const SizedBox(height: 12),
                    AppTextField(
                      label: 'Notes',
                      controller: _notes,
                      hint: 'Add additional details\u2026',
                      maxLines: 3,
                    ),
                  ],
                  if (_tagsOpen) ...[
                    const SizedBox(height: 12),
                    TagInputField(
                        tags: _tags,
                        onChanged: (t) => setState(() => _tags = t)),
                  ],
                  const SizedBox(height: 10),
                  AmountKeypad(controller: _amount),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 16),
            child: AppButton(
              label: widget.allowTypeSwitch && widget.initial == null
                  ? (isIncome ? 'Save income' : 'Save expense')
                  : widget.submitLabel,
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
