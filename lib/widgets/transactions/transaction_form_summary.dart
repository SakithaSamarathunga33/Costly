// ignore_for_file: invalid_use_of_protected_member
// (extension on the form's State: setState is called from here.)

part of 'transaction_form.dart';

/// What editing opens on: one line per detail of the transaction, each
/// opening only its own editor (Five Cents' detail sheet, 1373608042).
extension _EditSummary on _TransactionFormState {
  Widget _summaryLines(BuildContext context, bool isIncome, String dateLabel) {
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    final type = isIncome ? MoneyType.income : MoneyType.expense;
    final wallet =
        widget.wallets.where((w) => w.id == _walletId).firstOrNull?.name ?? '';
    final paid = isIncome ? 'Paid into' : 'Paid from';
    return OpenList(children: [
      _line(
        context,
        id: 'amount',
        name: 'Amount',
        value: MoneyText.spoken(type, amount, widget.currencySymbol),
        onTap: () => _openStep('amount', 0),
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
      _line(
        context,
        id: 'category',
        name: 'Category',
        value: _category,
        onTap: () => _openStep('category', 1),
        leading: _categoryIcon(),
      ),
      if (_showWallet)
        _line(
          context,
          id: 'wallet',
          name: paid,
          value: wallet,
          onTap: () => _pickWallet(paid),
        ),
      _dateMenu(
        key: const ValueKey('edit-date'),
        dateLabel: dateLabel,
        // Named below like the other lines; the menu button adds no role.
        tooltip: '',
        child: Semantics(
          button: true,
          label: 'Date, $dateLabel',
          excludeSemantics: true,
          child: _lineBody(
            context,
            name: 'Date',
            value: dateLabel,
            trailing: Symbols.expand_more_rounded,
            focused: _dateFocused,
          ),
        ),
      ),
      _line(
        context,
        id: 'note',
        name: 'Note',
        value: _title.text.trim(),
        onTap: () => _editText('Note', _title, 'Add a note (optional)'),
      ),
      _line(
        context,
        id: 'details',
        name: 'More details',
        value: _notes.text.trim(),
        onTap: () => _editText(
            'More details', _notes, 'Add additional details…',
            maxLines: 3),
      ),
      _line(
        context,
        id: 'tags',
        name: 'Tags',
        value: _tags.map((t) => '#$t').join(' '),
        onTap: _editTags,
      ),
      _line(
        context,
        id: 'receipt',
        name: 'Receipt',
        value: _hasReceipt ? 'Attached' : '',
        onTap: _receiptActions,
      ),
    ]);
  }

  /// The category's own icon; one no longer offered shows its stored look.
  Widget _categoryIcon() {
    final option =
        _options(_type).where((o) => o.name == _category).firstOrNull;
    return CategoryIcon(
      icon: option?.icon ?? getCategoryIconByName(_category),
      color: option?.color ?? getCategoryColor(_category),
      logoAsset: option?.logoAsset,
      size: 32,
    );
  }

  Widget _line(
    BuildContext context, {
    required String id,
    required String name,
    required String value,
    required VoidCallback onTap,
    Widget? leading,
    Widget? child,
  }) =>
      PressScale(
        child: Tappable(
          key: ValueKey('edit-$id'),
          label: '$name, ${value.isEmpty ? 'Add' : value}',
          radius: AppRadius.sm,
          // Keyboard focus comes back to the line whose step was open.
          focusNode: id == _openLine ? _summaryFocus : null,
          onTap: _saving ? null : onTap,
          child: _lineBody(context,
              name: name, value: value, leading: leading, child: child),
        ),
      );

  /// Name, value and chevron. The value goes under the name at large text,
  /// where the two no longer fit side by side.
  Widget _lineBody(
    BuildContext context, {
    required String name,
    required String value,
    Widget? leading,
    Widget? child,
    IconData trailing = Symbols.chevron_right_rounded,
    bool focused = false,
  }) {
    final colors = context.colors;
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final label = Text(name,
        style: AppTypography.bodyLarge.copyWith(color: colors.textSecondary));
    final shown = Row(children: [
      if (leading != null) ...[leading, const SizedBox(width: 10)],
      Flexible(
        child: child ??
            Text(
              value.isEmpty ? 'Add' : value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelLarge.copyWith(
                  fontWeight: FontWeight.w500,
                  color: value.isEmpty ? colors.lavender : colors.textPrimary),
            ),
      ),
    ]);
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(vertical: 8),
      foregroundDecoration: focused
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: colors.ring, width: 2),
            )
          : null,
      child: Row(children: [
        Expanded(
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [label, const SizedBox(height: 2), shown],
                )
              : Row(children: [
                  Expanded(flex: 2, child: label),
                  const SizedBox(width: 12),
                  Expanded(flex: 3, child: shown),
                ]),
        ),
        const SizedBox(width: 8),
        Icon(trailing, size: 20, color: colors.textSecondary),
      ]),
    );
  }

  void _openStep(String line, int step) => setState(() {
        _openLine = line;
        _step = step;
      });

  Future<void> _pickWallet(String title) async {
    final id = await showWalletPicker(context,
        wallets: widget.wallets, selectedId: _walletId, title: title);
    if (id == null || !mounted) return;
    setState(() {
      _walletId = id;
      _walletTouched = true;
    });
  }

  Future<void> _editText(
          String title, TextEditingController controller, String hint,
          {int maxLines = 1}) =>
      _editInSheet(
        title,
        (ctx, _) => AppTextField(
          label: title,
          controller: controller,
          hint: hint,
          maxLines: maxLines,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted:
              maxLines == 1 ? (_) => Navigator.of(ctx).maybePop() : null,
        ),
      );

  Future<void> _editTags() async {
    _typedTag.clear();
    await _editInSheet(
      'Tags',
      (ctx, setSheet) => TagInputField(
        tags: _tags,
        controller: _typedTag,
        onChanged: (t) {
          setState(() => _tags = t);
          setSheet(() {});
        },
      ),
    );
    // A tag typed but not entered counts too.
    if (mounted) setState(() => _tags = withTag(_tags, _typedTag.text));
  }

  Future<void> _editInSheet(
          String title, Widget Function(BuildContext, StateSetter) field) =>
      showAppBottomSheet<void>(
        context,
        title: title,
        action: Builder(
          builder: (ctx) => AppButton(
            label: 'Done',
            onPressed: () => Navigator.of(ctx).maybePop(),
          ),
        ),
        child: Builder(
          builder: (ctx) => CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): () =>
                  Navigator.of(ctx).maybePop(),
            },
            child: StatefulBuilder(builder: field),
          ),
        ),
      );
}
