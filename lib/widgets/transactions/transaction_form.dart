import 'dart:math' as math;
import '../../utils/image_url.dart';
import 'package:flutter/material.dart';
import '../money/category_icon.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/transaction_model.dart';
import '../../utils/category_order.dart';
import '../../utils/split.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'package:intl/intl.dart';
import '../../utils/top_toast.dart';
import '../feedback/app_button.dart';
import '../feedback/confirm_dialog.dart';
import '../feedback/tappable.dart';
import '../inputs/amount_input.dart';
import '../inputs/app_text_field.dart';
import '../inputs/category_editor_sheet.dart';
import '../inputs/category_selector.dart';
import '../inputs/wallet_picker.dart';
import '../inputs/segmented_toggle.dart';
import '../layout/app_bottom_sheet.dart';
import '../money/money_text.dart';
import '../app_animations.dart';
import '../tag_input_field.dart';
import 'split_editor.dart';
import 'shop_strip.dart';
import '../../utils/shops.dart';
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

  /// A newly picked receipt photo, stored by the host on save.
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
    this.draft,
    this.pickReceipt,
    this.wallets = const [],
    this.initialWalletId,
    this.usageCount,
    this.recentCategories = const [],
    this.guessCategory,
  });

  /// Category last used with this title, or null; preselected when a new
  /// entry moves on to the category step and the user has not picked one.
  final String? Function(String type, String title)? guessCategory;

  /// Category names, most used / most recent first. The grid lists these
  /// first; with no history it keeps the stored order.
  final List<String> recentCategories;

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

  /// Title, amount, date and note for a new transaction (a bank SMS); the
  /// form stays in add mode. Ignored when [initial] is set.
  final TransactionModel? draft;

  final Future<XFile?> Function(ImageSource source)? pickReceipt;

  /// The account's wallets. The Wallet pill appears only with more than one.
  final List<WalletOption> wallets;

  /// Stored wallet when editing, else the last used or the default one.
  final String? initialWalletId;

  /// How many saved transactions use [option]; shown in the delete warning.
  final int Function(String type, CategoryOption option)? usageCount;

  /// Set by the sheet header's Scan button (outside this widget); the form
  /// opens the camera for a receipt photo, then clears it.
  static final scanRequested = ValueNotifier<bool>(false);

  @override
  State<TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends State<TransactionForm> {
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  final ScrollController _scroll = ScrollController();
  late String _type;
  late String _category;
  late DateTime _date;
  late List<String> _tags;
  late String _snapshot;
  bool _saving = false;

  /// 0 = type, amount, date, details and note; 1 = category, wallet and
  /// Save. Add and edit both open on 0.
  int _stepIndex = 0;
  int get _step => _stepIndex;
  set _step(int v) {
    if (v == _stepIndex) return;
    _stepIndex = v;
    _stepped = true;
  }

  /// False until the first step change: the sheet's own entrance covers
  /// the first step, so it does not animate twice.
  bool _stepped = false;
  bool _categoryTouched = false;

  /// The shop picked in the Shops row, or the one a title consisting only of
  /// its name implies (set in initState). A note that merely mentions a shop
  /// ("Lunch at KFC") selects nothing.
  Shop? _shop;
  XFile? _receiptFile;
  String? _receiptUrl;
  bool _splitting = false;
  List<SplitPart> _parts = const [];
  String? _walletId;
  bool _walletTouched = false;
  String? _amountError;
  final _amountFocus = FocusNode();
  final _detailsFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    final seed = initial ?? widget.draft;
    _title = TextEditingController(text: seed?.title ?? '');
    _shop = shopNamed(_title.text);
    _amount = TextEditingController(
        text: seed == null || seed.amount <= 0
            ? ''
            : (seed.amount == seed.amount.roundToDouble()
                ? seed.amount.toStringAsFixed(0)
                : seed.amount.toStringAsFixed(2)));
    _notes = TextEditingController(text: seed?.notes ?? '');
    _type = widget.initialType;
    _date = seed?.date ?? DateTime.now();
    _tags = List.of(initial?.tags ?? const <String>[]);
    _receiptUrl = initial?.receiptUrl;
    _walletId = widget.initialWalletId;
    final options = _options(_type);
    // Edit keeps the stored category even if it is not (yet) among the options.
    _category = initial != null
        ? initial.category
        : (widget.initialCategory != null &&
                options.any((o) => o.name == widget.initialCategory)
            ? widget.initialCategory!
            : (options.isNotEmpty ? options.first.name : ''));
    _snapshot = _snap();
    TransactionForm.scanRequested.addListener(_scan);
    for (final c in [_title, _amount, _notes]) {
      c.addListener(() => setState(() {}));
    }
    // The error clears as soon as the amount is fixed.
    _amount.addListener(() {
      final a = double.tryParse(_amount.text.trim());
      if (_amountError != null && a != null && a > 0) _amountError = null;
    });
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

  /// Header Scan: a receipt photo from the camera, attached on save.
  Future<void> _scan() async {
    if (!TransactionForm.scanRequested.value) return;
    TransactionForm.scanRequested.value = false;
    if (widget.pickReceipt == null) return;
    final file = await widget.pickReceipt!(ImageSource.camera);
    if (file == null || !mounted) return;
    setState(() => _receiptFile = file);
    showTopToast(context, 'Receipt attached');
  }

  @override
  void dispose() {
    TransactionForm.scanRequested.removeListener(_scan);
    _title.dispose();
    _amount.dispose();
    _notes.dispose();
    _amountFocus.dispose();
    _detailsFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _snap() =>
      '${_title.text}|${_amount.text}|${_notes.text}|$_type|$_category|${_date.year}-${_date.month}-${_date.day}|${_tags.join(',')}|${_receiptFile?.name}|$_receiptUrl|$_splitting|$_walletId';

  bool get _dirty => _snap() != _snapshot;

  List<CategoryOption> _options(String type) => orderByUsage(
      widget.categoriesFor(type), (o) => o.name, widget.recentCategories);

  String _firstCategory(String type) {
    final options = _options(type);
    return options.isNotEmpty ? options.first.name : '';
  }

  /// The amount, or null after showing the inline error and moving focus
  /// back to the figure (on the amount step).
  double? _validAmount() {
    final amount = double.tryParse(_amount.text.trim());
    if (amount != null && amount > 0) return amount;
    setState(() {
      _amountError = 'Enter an amount above 0';
      _step = 0;
    });
    _amountFocus.requestFocus();
    return null;
  }

  void _next() {
    if (_validAmount() == null) return;
    final guess = _categoryTouched || widget.initial != null
        ? null
        : widget.guessCategory?.call(_type, _title.text.trim());
    setState(() {
      if (guess != null && _options(_type).any((o) => o.name == guess)) {
        _category = guess;
      }
      _step = 1;
    });
  }

  Future<void> _submit() async {
    final amount = _validAmount();
    if (amount == null) return;
    if (_splitting && !splitIsValid(amount, _parts)) {
      showTopToast(context, 'Split parts must add up to the total',
          isError: true);
      return;
    }
    setState(() => _saving = true);
    var ok = false;
    try {
      ok = await widget.onSubmit(TransactionFormResult(
        // Title is optional: it falls back to the category name.
        title: _title.text.trim().isEmpty
            ? (_splitting ? _parts.first.category : _category)
            : _title.text.trim(),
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

  /// A shop from the Shops row. It names the transaction only when there is
  /// no note yet (or the note is just another shop's name): a typed note is
  /// never overwritten. Its category is picked when this form offers it and
  /// differs. Clearing always unpicks, and empties a title that was only the
  /// shop's name.
  void _pickShop(Shop? shop, List<CategoryOption> options) {
    setState(() {
      final previous = _shop;
      _shop = shop;
      if (shop == null) {
        if (previous != null && shopNamed(_title.text) == previous) {
          _title.clear();
        }
        return;
      }
      if (_title.text.trim().isEmpty || shopNamed(_title.text) != null) {
        _title.text = shop.name;
      }
      if (shop.category != _category &&
          options.any((o) => o.name == shop.category)) {
        _category = shop.category;
        _categoryTouched = true;
      }
    });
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
        : Image(image: receiptImage(_receiptUrl!));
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
    setState(() {
      _category = result.name;
      _categoryTouched = true;
    });
  }

  /// Lists the custom categories with Edit and Delete, so managing them is
  /// visible rather than hidden behind a long press.
  Future<void> _manageCategories() async {
    await showAppBottomSheet<void>(
      context,
      title: 'Manage categories',
      child: StatefulBuilder(
        builder: (ctx, setSheet) {
          final colors = ctx.colors;
          final custom =
              widget.categoriesFor(_type).where((o) => o.isCustom).toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (custom.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text('You have not added any categories yet.',
                      style: AppTypography.bodyLarge.copyWith(
                          fontWeight: FontWeight.w400,
                          color: colors.textSecondary)),
                ),
              for (final o in custom)
                Row(
                  children: [
                    CategoryIcon(icon: o.icon, color: o.color, size: 34),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(o.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLarge.copyWith(
                              fontWeight: FontWeight.w500,
                              color: colors.textPrimary)),
                    ),
                    IconButton(
                      tooltip: 'Edit ${o.name}',
                      icon: Icon(Symbols.edit_rounded,
                          size: 20, color: colors.textSecondary),
                      onPressed: () async {
                        await _editCategory(o);
                        if (ctx.mounted) setSheet(() {});
                      },
                    ),
                    IconButton(
                      tooltip: 'Delete ${o.name}',
                      icon: Icon(Symbols.delete_rounded,
                          size: 20, color: colors.danger),
                      onPressed: () async {
                        await _deleteCategory(o);
                        if (ctx.mounted) setSheet(() {});
                      },
                    ),
                  ],
                ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'New category',
                variant: AppButtonVariant.secondary,
                size: AppButtonSize.medium,
                icon: Symbols.add_rounded,
                onPressed: () async {
                  await _addCategory();
                  if (ctx.mounted) setSheet(() {});
                },
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          );
        },
      ),
    );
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
      title: 'Edit category',
      submitLabel: 'Save category',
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
    final n = widget.usageCount?.call(_type, option);
    final what = n == null
        ? 'all transactions in it'
        : n == 0
            ? 'no transactions use it'
            : n == 1
                ? '1 transaction will be deleted with it'
                : '$n transactions will be deleted with it';
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete category?',
      message: 'Delete "${option.name}": $what. This cannot be undone.',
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

  Future<void> _pickDate() async {
    final lastDate = widget.lastDate ?? DateTime.now();
    final floor = DateTime(2020);
    final firstDate = _date.isBefore(floor) ? _date : floor;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(lastDate)
          ? lastDate
          : (_date.isBefore(firstDate) ? firstDate : _date),
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  /// How many optional details are filled in; shown on the Details button.
  /// The note (title) has its own field on the sheet, so it is not counted.
  int get _detailCount =>
      (_notes.text.trim().isNotEmpty ? 1 : 0) +
      (_tags.isNotEmpty ? 1 : 0) +
      (_hasReceipt ? 1 : 0) +
      (_splitting ? 1 : 0);

  Widget _detailRow(BuildContext ctx,
      {required IconData icon,
      required String label,
      required String value,
      required VoidCallback onTap}) {
    final colors = ctx.colors;
    return Tappable(
      label: value.isEmpty ? label : '$label, $value',
      radius: AppRadius.sm,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Icon(icon, size: 20, color: colors.textSecondary),
          const SizedBox(width: 14),
          Expanded(
            child: Text(label,
                style: AppTypography.labelLarge.copyWith(
                    fontWeight: FontWeight.w500, color: colors.textPrimary)),
          ),
          if (value.isNotEmpty)
            Flexible(
              child: Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelMedium
                      .copyWith(color: colors.textSecondary)),
            ),
          const SizedBox(width: 4),
          Icon(Symbols.chevron_right_rounded,
              size: 20, color: colors.textSecondary),
        ]),
      ),
    );
  }

  /// Notes, tags, receipt and split in one sheet. Fields are bound
  /// straight to the form's controllers and state, so Done is only a close.
  Future<void> _openDetails() async {
    final action = await showAppBottomSheet<String>(
      context,
      title: 'Details',
      action: Builder(
        builder: (ctx) => AppButton(
          label: 'Done',
          onPressed: () => Navigator.of(ctx).maybePop(),
        ),
      ),
      child: Builder(builder: (sheetCtx) {
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                Navigator.of(sheetCtx).maybePop(),
          },
          child: StatefulBuilder(builder: (ctx, setSheet) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  label: 'Notes',
                  controller: _notes,
                  hint: 'Add additional details…',
                  maxLines: 3,
                  autofocus: true,
                ),
                const SizedBox(height: 12),
                TagInputField(
                    tags: _tags,
                    onChanged: (t) {
                      setState(() => _tags = t);
                      setSheet(() {});
                    }),
                _detailRow(ctx,
                    icon: Symbols.receipt_long_rounded,
                    label: 'Receipt',
                    value: _hasReceipt ? 'Attached' : '', onTap: () async {
                  await _receiptActions();
                  if (ctx.mounted) setSheet(() {});
                }),
                if (_canSplit)
                  _detailRow(ctx,
                      icon: Symbols.call_split_rounded,
                      label:
                          _splitting ? 'Split bill · edit' : 'Split this bill',
                      value: '',
                      onTap: () =>
                          Navigator.of(ctx).pop(_splitting ? 'edit' : 'split')),
                if (_canSplit && _splitting)
                  _detailRow(ctx,
                      icon: Symbols.close_rounded,
                      label: 'Turn off split',
                      value: '', onTap: () {
                    setState(() => _splitting = false);
                    setSheet(() {});
                  }),
              ],
            );
          }),
        );
      }),
    );
    if (!mounted) return;
    if (action == 'split') setState(() => _splitting = true);
    _detailsFocus.requestFocus();
  }

  /// Field-like pill: icon, value and a down chevron (date, details, wallet).
  Widget _dropPill(
    BuildContext context, {
    required IconData icon,
    required String text,
    Widget? badge,
    bool shrinkToFit = false,
  }) {
    final colors = context.colors;
    final label = Text(text,
        maxLines: 1,
        overflow: shrinkToFit ? null : TextOverflow.ellipsis,
        style: AppTypography.labelLarge
            .copyWith(fontWeight: FontWeight.w500, color: colors.textPrimary));
    return Container(
      // Shrinking labels differ in height, so paired pills take one fixed
      // height that still grows with the text size.
      height: shrinkToFit
          ? math.max(46.0, 16 + MediaQuery.textScalerOf(context).scale(22))
          : null,
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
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
          child: shrinkToFit
              // Short labels in a half-width pill: at large text sizes they
              // shrink just enough to fit rather than truncate.
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: label,
                )
              : label,
        ),
        if (badge != null) ...[badge, const SizedBox(width: 4)],
        Icon(Symbols.expand_more_rounded,
            size: 20, color: colors.textSecondary),
      ]),
    );
  }

  /// Today / Yesterday / Pick date… behind the date pill.
  Widget _datePill(BuildContext context, String dateLabel) {
    return PopupMenuButton<int>(
      tooltip: 'Date: $dateLabel',
      position: PopupMenuPosition.under,
      onSelected: (v) {
        final now = DateTime.now();
        switch (v) {
          case 0:
            setState(() => _date = now);
          case 1:
            setState(() => _date = now.subtract(const Duration(days: 1)));
          default:
            _pickDate();
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 0, child: Text('Today')),
        PopupMenuItem(value: 1, child: Text('Yesterday')),
        PopupMenuItem(value: 2, child: Text('Pick date')),
      ],
      child: _dropPill(context,
          icon: Symbols.calendar_today_rounded,
          text: dateLabel,
          shrinkToFit: true),
    );
  }

  /// Opens the Details sheet; the badge counts filled details.
  Widget _detailsPill(BuildContext context) {
    final colors = context.colors;
    final n = _detailCount;
    return Tappable(
      key: const ValueKey('details-button'),
      label: n == 0 ? 'Add details' : 'Details, $n added',
      focusNode: _detailsFocus,
      radius: AppRadius.md,
      onTap: _openDetails,
      child: _dropPill(
        context,
        icon: Symbols.sell_rounded,
        text: 'Details',
        shrinkToFit: true,
        badge: n == 0
            ? null
            : Container(
                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(10)),
                child: Text('$n',
                    style: AppTypography.labelSmall.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w700)),
              ),
      ),
    );
  }

  /// The optional title, inline as "Add a note" with a live 0/100 count.
  Widget _noteField(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
      decoration: BoxDecoration(
        color: colors.isDark ? colors.surfaceVariant : colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      child: Row(children: [
        Icon(Symbols.edit_rounded, size: 20, color: colors.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: _title,
            maxLines: 1,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [
              LengthLimitingTextInputFormatter(kMaxSingleLine),
            ],
            style: AppTypography.bodyLarge.copyWith(color: colors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Add a note (optional)',
              hintStyle:
                  AppTypography.bodyLarge.copyWith(color: colors.placeholder),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        const SizedBox(width: 8),
        ExcludeSemantics(
          child: Text('${_title.text.length}/$kMaxSingleLine',
              style: AppTypography.bodySmall
                  .copyWith(color: colors.textSecondary)),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final options = _options(_type);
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
    final now = DateTime.now();
    final isToday = DateUtils.isSameDay(_date, now);
    final isYesterday =
        DateUtils.isSameDay(_date, now.subtract(const Duration(days: 1)));
    final dateLabel = isToday
        ? 'Today'
        : isYesterday
            ? 'Yesterday'
            : DateFormat('d MMM yyyy').format(_date);

    final amountStep = <Widget>[
      if (widget.allowTypeSwitch) ...[
        SegmentedToggle<String>(
          options: [
            SegmentOption('expense', 'Expense',
                icon: Symbols.north_east_rounded, iconColor: colors.expense),
            SegmentOption('income', 'Income',
                icon: Symbols.south_west_rounded, iconColor: colors.income),
          ],
          value: _type,
          height: 52,
          onChanged: (v) => setState(() {
            _type = v;
            _category = _firstCategory(v);
            _categoryTouched = false;
            // Only expenses split.
            _splitting = false;
          }),
        ),
        const SizedBox(height: 12),
      ],
      AmountInput(
        controller: _amount,
        currencySymbol: widget.currencySymbol,
        type: isIncome ? MoneyType.income : MoneyType.expense,
        focusNode: _amountFocus,
        errorText: _amountError,
        onSubmit: _next,
        boxed: true,
      ),
      const SizedBox(height: 10),
      // Two equal halves of the row, one line each, so both pills share a
      // width and a height.
      Row(children: [
        Expanded(child: _datePill(context, dateLabel)),
        const SizedBox(width: 10),
        Expanded(child: _detailsPill(context)),
      ]),
      const SizedBox(height: 12),
      _noteField(context),
    ];

    final categoryStep = <Widget>[
      _summaryChip(context, isIncome),
      const SizedBox(height: 16),
      // One tap names a Sri Lankan shop and picks its category; expenses
      // only, and not while the bill is being split.
      if (!isIncome && !_splitting) ...[
        Semantics(
          header: true,
          child: Text('Shops',
              style: AppTypography.titleMedium
                  .copyWith(color: colors.textPrimary)),
        ),
        const SizedBox(height: 8),
        ShopStrip(
          selected: _shop,
          onSelected: (shop) => _pickShop(shop, options),
        ),
        const SizedBox(height: 16),
      ],
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Semantics(
              header: true,
              child: Text(_splitting ? 'Split bill' : 'Category',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleMedium
                      .copyWith(color: colors.textPrimary)),
            ),
          ),
          Tappable(
            label: 'Manage categories',
            onTap: _manageCategories,
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('Manage',
                    style: AppTypography.labelLarge
                        .copyWith(color: colors.lavender)),
                const SizedBox(width: 4),
                Icon(Symbols.settings_rounded,
                    size: 18, color: colors.lavender),
              ]),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      _splitting
          ? SplitEditor(
              total: double.tryParse(_amount.text.trim()) ?? 0,
              options: options,
              currencySymbol: widget.currencySymbol,
              onChanged: (p) => _parts = p,
            )
          : CategorySelector(
              wrap: true,
              options: options,
              selected: _category,
              onSelected: (n) => setState(() {
                _category = n;
                _categoryTouched = true;
              }),
              onAddNew: _addCategory,
              onLongPressCustom: _customCategoryActions,
              onEditCustom: _editCategory,
              onDeleteCustom: _deleteCategory,
            ),
      // Which wallet pays sits with what it pays for; only shown with two or
      // more wallets.
      if (_showWallet) ...[
        const SizedBox(height: 14),
        Tappable(
          label: 'Wallet: $_walletName',
          radius: AppRadius.md,
          onTap: _pickWallet,
          child: _dropPill(context,
              icon: Symbols.account_balance_wallet_rounded, text: _walletName),
        ),
      ],
    ];

    return PopScope(
      canPop: !_dirty && _step == 0,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        // Back walks the steps before it offers to close the sheet.
        if (_step != 0) {
          setState(() => _step = 0);
          return;
        }
        final discard = await showConfirmDialog(
          context,
          title: 'Discard changes?',
          message: 'You have unsaved changes that will be lost.',
          confirmLabel: 'Discard',
          destructive: true,
        );
        if (discard && context.mounted) Navigator.of(context).pop();
      },
      child: LayoutBuilder(builder: (context, c) {
        // Keys shrink (never under 44) before anything is allowed to scroll.
        final keyHeight = c.maxHeight >= 700 ? 48.0 : 44.0;
        final steps = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _step == 0 ? amountStep : categoryStep,
        );
        return Column(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                label: 'Transaction details',
                child: Stack(
                  children: [
                    Scrollbar(
                      controller: _scroll,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _scroll,
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.only(top: 12, bottom: 12),
                        // Keyed by step, so only the incoming step animates
                        // and the shared focus node never mounts twice.
                        child: _stepped
                            ? ScreenEntrance(
                                key: ValueKey(_step),
                                duration: AppMotion.normal,
                                beginOffset: const Offset(0.04, 0),
                                child: steps,
                              )
                            : steps,
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: _MoreBelowHint(controller: _scroll),
                    ),
                  ],
                ),
              ),
            ),
            if (_step == 0) ...[
              const SizedBox(height: 10),
              AmountKeypad(controller: _amount, keyHeight: keyHeight),
            ],
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 16),
              child: _step == 0
                  ? AppButton(
                      label: 'Next',
                      trailingArrow: true,
                      onPressed: _next,
                    )
                  : AppButton(
                      label: widget.allowTypeSwitch && widget.initial == null
                          ? (isIncome ? 'Save Income' : 'Save Expense')
                          : widget.submitLabel,
                      loading: _saving,
                      trailingArrow: true,
                      onPressed: _saving ? null : _submit,
                    ),
            ),
          ],
        );
      }),
    );
  }

  /// Top of the category step: the amount and note from step one. Tapping
  /// it goes back to change them.
  Widget _summaryChip(BuildContext context, bool isIncome) {
    final colors = context.colors;
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    final type = isIncome ? MoneyType.income : MoneyType.expense;
    final note = _title.text.trim();
    return Tappable(
      label: 'Change amount, '
          '${MoneyText.spoken(type, amount, widget.currencySymbol)}'
          '${note.isEmpty ? '' : ', $note'}',
      radius: AppRadius.md,
      onTap: () => setState(() => _step = 0),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: colors.isDark ? colors.surfaceVariant : colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: colors.border),
          boxShadow: AppShadows.card(colors),
        ),
        child: Row(children: [
          // One Expanded for amount and note, so the pencil always ends the
          // row; a loose Flexible next to a Spacer left it mid-chip.
          Expanded(
            child: Row(children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MoneyText(
                    amount: amount,
                    type: type,
                    size: MoneySize.title,
                    currencySymbol: widget.currencySymbol,
                  ),
                ),
              ),
              if (note.isNotEmpty) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Text(note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyLarge
                          .copyWith(color: colors.textSecondary)),
                ),
              ],
            ]),
          ),
          const SizedBox(width: 8),
          Icon(Symbols.edit_rounded, size: 20, color: colors.textSecondary),
        ]),
      ),
    );
  }
}

/// A fade and a down chevron at the foot of the scroll area while more
/// content waits below it, so the scrolling is discoverable.
class _MoreBelowHint extends StatelessWidget {
  const _MoreBelowHint({required this.controller});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final more = controller.hasClients &&
              controller.position.hasContentDimensions &&
              controller.position.extentAfter > 8;
          return AnimatedOpacity(
            opacity: more ? 1 : 0,
            duration: AppMotion.of(context, AppMotion.fast),
            child: Container(
              height: 34,
              alignment: Alignment.bottomLeft,
              padding: const EdgeInsets.only(left: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [colors.surface.withValues(alpha: 0), colors.surface],
                ),
              ),
              child: ExcludeSemantics(
                child: Icon(Symbols.keyboard_arrow_down_rounded,
                    size: 20, color: colors.textSecondary),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Header "Scan" pill on the add sheets: asks the form below for a receipt
/// photo from the camera. Shown only when receipts are configured.
class ScanReceiptButton extends StatelessWidget {
  const ScanReceiptButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tappable(
      label: 'Scan receipt',
      radius: AppRadius.md,
      onTap: () => TransactionForm.scanRequested.value = true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: colors.isDark ? 0.18 : 0.08),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Symbols.document_scanner_rounded,
              size: 20, color: colors.lavender),
          const SizedBox(width: 8),
          Text('Scan',
              style: AppTypography.labelLarge.copyWith(color: colors.lavender)),
        ]),
      ),
    );
  }
}
