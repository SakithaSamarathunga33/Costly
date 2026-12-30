import 'dart:math' as math;
import '../../utils/image_url.dart';
import 'package:flutter/material.dart';
import '../money/category_icon.dart';
import 'package:flutter/semantics.dart' show FocusSemanticEvent;
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../models/transaction_model.dart';
import '../../utils/category_order.dart';
import '../../utils/constants.dart';
import '../../utils/fx_rates.dart';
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
import '../inputs/fx_rate_sheet.dart';
import '../inputs/menu_choice.dart';
import '../inputs/wallet_picker.dart';
import '../inputs/segmented_toggle.dart';
import '../layout/app_bottom_sheet.dart';
import '../layout/moon_disc.dart';
import '../layout/open_list.dart';
import '../money/money_text.dart';
import '../app_animations.dart';
import '../tag_input_field.dart';
import 'split_editor.dart';
import 'shop_strip.dart';
import '../../utils/moon_budget.dart';
import '../../utils/shops.dart';
import 'package:material_symbols_icons/symbols.dart';

part 'transaction_form_categories.dart';
part 'transaction_form_details.dart';
part 'transaction_form_summary.dart';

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
    this.amountRect,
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

  /// Where the summary pill showed the amount when Save was pressed, so the
  /// confirmation can carry it from there; null when it was not on screen.
  final Rect? amountRect;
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
    this.foreign,
    this.pickReceipt,
    this.wallets = const [],
    this.monthBudget,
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

  /// The bank's charge when it was in another currency: shown under the
  /// amount with its rate, which can be changed there.
  final ForeignCharge? foreign;

  final Future<XFile?> Function(ImageSource source)? pickReceipt;

  /// The account's wallets. The Wallet pill appears only with more than one.
  final List<WalletOption> wallets;

  /// This month's budget and what is spent of it, for "After this". Null
  /// without a budget, or while Home hides its amounts.
  final ({double limit, double spent})? monthBudget;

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
  /// Save. Adding opens on 0. Editing opens on [_summaryStep], a line per
  /// detail, and 0 and 1 edit just the amount or the category from there.
  static const _summaryStep = 2;
  bool get _editing => widget.initial != null;
  int get _firstStep => _editing ? _summaryStep : 0;
  late int _stepIndex = _firstStep;
  int get _step => _stepIndex;
  set _step(int v) {
    if (v == _stepIndex) return;
    // Where the amount was, so the next step can carry it from there.
    _carryFrom = paintedRect(_stepIndex == 0 ? _figureKey : _pillAmountKey);
    _stepIndex = v;
    _stepped = true;
    // The focused control left with the old step; a keyboard user carries on
    // from the amount (step one), the summary pill (step two) or, editing,
    // the line that was open.
    if (FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) (v == 0 ? _amountFocus : _summaryFocus).requestFocus();
      });
    }
    if (_editing) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showOpenLine());
    }
  }

  /// Editing: starts a step at its top and, back on the summary, shows the
  /// line just edited. A screen reader goes there too, as the control it was
  /// on has left.
  void _showOpenLine() {
    if (!mounted) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    final target = (_step == 0 ? _amountFocus : _summaryFocus).context;
    if (target == null) return;
    if (_step == _summaryStep) Scrollable.ensureVisible(target);
    target.findRenderObject()?.sendSemanticsEvent(const FocusSemanticEvent());
  }

  final _summaryFocus = FocusNode();

  /// The summary line whose step is or was last open ('amount' / 'category').
  String _openLine = 'amount';

  /// Text in the Tags sheet's field, entered or not.
  final _typedTag = TextEditingController();

  /// Keyboard focus is on the date pill (its menu button draws no ring of
  /// its own over the pill's fill).
  bool _dateFocused = false;

  /// Screen rect of the amount on the step just left; null before the first
  /// step change.
  Rect? _carryFrom;
  final _figureKey = GlobalKey();
  final _pillAmountKey = GlobalKey();

  /// The pill whose menu or sheet is open ('date' / 'details'): its chevron
  /// turns up meanwhile.
  String? _openPill;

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
  late ForeignCharge? _foreign = widget.foreign;
  final _amountFocus = FocusNode();

  /// Bumped to shake the figure: a refused key or Next with no amount.
  final _shakeAmount = ValueNotifier<int>(0);
  final _detailsFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    final seed = initial ?? widget.draft;
    // Saving without a note names a row after its category. Editing shows that
    // as no note, so the name follows a new category.
    _title = TextEditingController(
        text: initial != null && initial.title == initial.category
            ? ''
            : seed?.title ?? '');
    _shop = shopNamed(_title.text);
    _amount = TextEditingController(
        text: seed == null || seed.amount <= 0 ? '' : _amountText(seed.amount));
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
    _typedTag.dispose();
    _amountFocus.dispose();
    _summaryFocus.dispose();
    _shakeAmount.dispose();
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
      _openLine = 'amount';
      _step = 0;
    });
    HapticFeedback.heavyImpact();
    _refuseAmount('Enter an amount above 0');
    _amountFocus.requestFocus();
    return null;
  }

  /// Shakes the figure and shows [why] under it. The line is a live region,
  /// which says nothing when the words do not change, so a repeat is read
  /// out here.
  void _refuseAmount(String why) {
    _shakeAmount.value++;
    if (_amountError == why) {
      AmountKeypad.announce(context, why);
    } else {
      setState(() => _amountError = why);
    }
  }

  void _next() {
    if (_validAmount() == null) return;
    if (_editing) {
      setState(() => _step = _summaryStep);
      return;
    }
    final guess = _categoryTouched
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
        amountRect: paintedRect(_pillAmountKey),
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

    final typeToggle = <Widget>[
      if (widget.allowTypeSwitch) ...[
        SegmentedToggle<String>(
          options: const [
            SegmentOption('expense', 'Expense'),
            SegmentOption('income', 'Income'),
          ],
          filled: true,
          value: _type,
          height: 46,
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
    ];

    final amountStep = <Widget>[
      if (!_editing) ...typeToggle,
      _Carried(CarryFrom(
        from: _carryFrom,
        anchor: _figureKey,
        child: AmountInput(
          controller: _amount,
          currencySymbol: widget.currencySymbol,
          type: isIncome ? MoneyType.income : MoneyType.expense,
          focusNode: _amountFocus,
          errorText: _amountError,
          shake: _shakeAmount,
          onSubmit: _next,
          figureKey: _figureKey,
        ),
      )),
      if (_foreign != null) ...[
        const SizedBox(height: 8),
        _foreignLine(context, _foreign!),
      ],
      if (!_editing) ...[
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
      ],
      if (!isIncome) _afterThis(context),
    ];

    final categoryStep = <Widget>[
      _Carried(_summaryChip(context, isIncome)),
      const SizedBox(height: 16),
      // One tap names a Sri Lankan shop and picks its category; expenses
      // only, not while the bill is being split, and not when editing, where
      // the note has its own line.
      if (!isIncome && !_splitting && !_editing) ...[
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
              child: Text(
                  _splitting
                      ? 'Split bill'
                      : isIncome
                          ? 'Where did it come from?'
                          : 'What was it for?',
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
              initialParts: _parts,
              onChanged: (p) => _parts = p,
            )
          : CategorySelector(
              wrap: true,
              options: options,
              selected: _category,
              onSelected: (n) => setState(() {
                _category = n;
                _categoryTouched = true;
                if (_editing) _step = _summaryStep;
              }),
              onAddNew: _addAndPick,
              onLongPressCustom: _customCategoryActions,
              onEditCustom: _editCategory,
              onDeleteCustom: _deleteCategory,
            ),
    ];

    final summaryStep = <Widget>[
      ...typeToggle,
      _Carried(_summaryLines(context, isIncome, dateLabel)),
    ];

    return PopScope(
      canPop: !_dirty && _step == _firstStep,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        // Back walks the steps before it offers to close the sheet.
        if (_step != _firstStep) {
          setState(() => _step = _firstStep);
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
        // Keys keep the 48dp touch target; on short screens the gaps between
        // rows close instead, before anything is allowed to scroll.
        final rowGap = c.maxHeight >= 700 ? 8.0 : 4.0;
        // Keyed by step, so only the incoming step animates and the shared
        // focus node never mounts twice. The amount is not faded in with the
        // rest: it is carried from where it was (Family's send → confirm).
        final steps = Column(
          key: ValueKey(_step),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final w in switch (_step) {
              0 => amountStep,
              1 => categoryStep,
              _ => summaryStep,
            })
              _stepped && w is! _Carried && w is! SizedBox
                  ? ScreenEntrance(
                      duration: AppMotion.normal,
                      beginOffset: const Offset(0.04, 0),
                      child: w,
                    )
                  : w,
          ],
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
                        child: steps,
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
              AmountKeypad(
                controller: _amount,
                keyHeight: 48,
                rowGap: rowGap,
                onRejected: _refuseAmount,
              ),
            ] else if (_showWallet && !_editing)
              // Which wallet pays, always in view over Save; only with two
              // or more.
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _walletPills(context, isIncome),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 16),
              child: _step != _summaryStep && (_editing || _step == 0)
                  ? AppButton(
                      label: _editing ? 'Done' : 'Next',
                      trailingArrow: !_editing,
                      onPressed: _next,
                    )
                  : AppButton(
                      label: widget.allowTypeSwitch && widget.initial == null
                          ? (isIncome ? 'Save income' : 'Save expense')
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

  /// What a new expense leaves of this month's budget, with Home's moon
  /// already at that phase; follows the figure as it is typed.
  Widget _afterThis(BuildContext context) {
    final month = widget.monthBudget;
    final now = DateTime.now();
    if (month == null ||
        widget.initial != null ||
        _date.year != now.year ||
        _date.month != now.month) {
      return const SizedBox.shrink();
    }
    final colors = context.colors;
    return ListenableBuilder(
      listenable: _amount,
      builder: (context, _) {
        final amount = double.tryParse(_amount.text.trim()) ?? 0;
        final after = MoonBudget(
            spent: month.spent + amount, limit: month.limit, now: now);
        final money = AppMoneyFormat.currency(
            widget.currencySymbol, after.left.abs(),
            decimalDigits: 0);
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (after.over)
                Icon(Symbols.error_rounded, size: 20, color: colors.danger)
              else
                MoonDisc(lit: after.lit, size: 22),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  after.over
                      ? 'After this: over budget by $money'
                      : '${amount > 0 ? 'After this: ' : ''}$money left',
                  style: AppTypography.bodyMedium.copyWith(
                      color: after.over ? colors.danger : colors.textSecondary,
                      fontFeatures: AppTypography.tabular),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// The wallets as pills in one sideways row; the chosen one has a ring.
  Widget _walletPills(BuildContext context, bool isIncome) {
    final colors = context.colors;
    return Row(children: [
      Text(isIncome ? 'Paid into' : 'Paid from',
          style:
              AppTypography.labelLarge.copyWith(color: colors.textSecondary)),
      const SizedBox(width: 12),
      Expanded(
          child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (i, w) in widget.wallets.indexed)
            Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
              child: ScrolledIntoView(
                  when: w.id == _walletId,
                  child: PressScale(
                    scale: 0.96,
                    child: Tappable(
                      label: 'Wallet: ${w.name}',
                      selected: w.id == _walletId,
                      radius: AppRadius.full,
                      onTap: () {
                        if (w.id != _walletId) HapticFeedback.selectionClick();
                        setState(() {
                          _walletId = w.id;
                          _walletTouched = true;
                        });
                      },
                      // The ring and fill move over with the choice.
                      child: AnimatedContainer(
                        duration: AppMotion.of(context, AppMotion.fast),
                        curve: AppMotion.standard,
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 8),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: w.id == _walletId
                              ? colors.primaryContainer
                              : colors.surfaceVariant,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          border: Border.all(
                              width: 2,
                              color: w.id == _walletId
                                  ? colors.lavender
                                  : Colors.transparent),
                        ),
                        child: AnimatedDefaultTextStyle(
                          duration: AppMotion.of(context, AppMotion.fast),
                          curve: AppMotion.standard,
                          style: AppTypography.labelLarge.copyWith(
                              color: w.id == _walletId
                                  ? colors.lavender
                                  : colors.textPrimary),
                          child: Text(w.name),
                        ),
                      ),
                    ),
                  )),
            ),
        ]),
      )),
    ]);
  }

  /// Top of the category step: the amount and note from step one. Tapping
  /// it goes back to change them. Arriving from step one, the amount is
  /// carried in from the figure while the pill around it fades in.
  Widget _summaryChip(BuildContext context, bool isIncome) {
    final colors = context.colors;
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    final type = isIncome ? MoneyType.income : MoneyType.expense;
    final note = _title.text.trim();
    final fadeIn = _carryFrom != null && !noMotion(context);
    return Tappable(
      label: '${_editing ? 'Back to summary' : 'Change amount'}, '
          '${MoneyText.spoken(type, amount, widget.currencySymbol)}'
          '${note.isEmpty ? '' : ', $note'}',
      radius: AppRadius.md,
      focusNode: _summaryFocus,
      onTap: () => setState(() => _step = _firstStep),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: fadeIn ? 0 : 1, end: 1),
        duration: AppMotion.normal,
        curve: AppMotion.standard,
        builder: (context, t, _) => Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: colors.surfaceVariant
                .withValues(alpha: colors.surfaceVariant.a * t),
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Row(children: [
            Opacity(
              opacity: t,
              child: Icon(Symbols.arrow_back_rounded,
                  size: 20, color: colors.textPrimary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Row(children: [
                Flexible(
                  child: CarryFrom(
                    from: _carryFrom,
                    anchor: _pillAmountKey,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: MoneyText(
                        key: _pillAmountKey,
                        amount: amount,
                        type: type,
                        size: MoneySize.title,
                        currencySymbol: widget.currencySymbol,
                      ),
                    ),
                  ),
                ),
                if (note.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Flexible(
                    child: Opacity(
                      opacity: t,
                      child: Text(note,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyLarge
                              .copyWith(color: colors.textSecondary)),
                    ),
                  ),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Marks a step's child that is carried across the step change rather than
/// faded in with the rest.
class _Carried extends StatelessWidget {
  const _Carried(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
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

/// An amount as the keypad would type it: no decimals when whole.
String _amountText(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
