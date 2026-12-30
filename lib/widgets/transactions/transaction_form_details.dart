// ignore_for_file: invalid_use_of_protected_member
// (extension on the form's State: setState is called from here.)

part of 'transaction_form.dart';

/// The Details sheet and the form's pills and note field (moved out of
/// transaction_form.dart; no behaviour of its own).
extension _DetailsAndPills on _TransactionFormState {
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
    setState(() => _openPill = 'details');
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
    setState(() {
      _openPill = null;
      if (action == 'split') _splitting = true;
    });
    _detailsFocus.requestFocus();
  }

  /// Field-like pill: icon, value and a down chevron (date, details, wallet).
  /// While its menu or sheet is [open] the chevron turns up, tying the pill
  /// to what it opened (Circle's pill that grows into its menu).
  Widget _dropPill(
    BuildContext context, {
    required IconData icon,
    required String text,
    Widget? badge,
    bool shrinkToFit = false,
    bool open = false,
    bool focused = false,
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
          ? math.max(48.0, 16 + MediaQuery.textScalerOf(context).scale(22))
          : null,
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: colors.isDark ? colors.surfaceVariant : colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      foregroundDecoration: focused
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: colors.ring, width: 2),
            )
          : null,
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
        AnimatedRotation(
          turns: open ? 0.5 : 0,
          duration: AppMotion.of(context, AppMotion.fast),
          curve: AppMotion.standard,
          child: Icon(Symbols.expand_more_rounded,
              size: 20, color: colors.textSecondary),
        ),
      ]),
    );
  }

  Widget _datePill(BuildContext context, String dateLabel) => _dateMenu(
        dateLabel: dateLabel,
        child: _dropPill(context,
            icon: Symbols.calendar_today_rounded,
            text: dateLabel,
            shrinkToFit: true,
            open: _openPill == 'date',
            focused: _dateFocused),
      );

  /// Today / Yesterday / Pick date… behind the date pill or summary line.
  Widget _dateMenu(
      {Key? key,
      required String dateLabel,
      required Widget child,
      String? tooltip}) {
    return Focus(
      key: key,
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) => setState(() => _dateFocused = f &&
          FocusManager.instance.highlightMode ==
              FocusHighlightMode.traditional),
      child: PopupMenuButton<int>(
        tooltip: tooltip ?? 'Date: $dateLabel',
        onOpened: () => setState(() => _openPill = 'date'),
        onCanceled: () => setState(() => _openPill = null),
        onSelected: (v) {
          setState(() => _openPill = null);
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
        itemBuilder: (context) {
          final now = DateTime.now();
          bool on(DateTime d) =>
              _date.year == d.year &&
              _date.month == d.month &&
              _date.day == d.day;
          final today = on(now);
          final yesterday = on(DateTime(now.year, now.month, now.day - 1));
          return [
            menuChoice(context, value: 0, label: 'Today', selected: today),
            menuChoice(context,
                value: 1, label: 'Yesterday', selected: yesterday),
            menuChoice(context,
                value: 2, label: 'Pick date', selected: !today && !yesterday),
          ];
        },
        child: PressScale(child: child),
      ),
    );
  }

  /// Opens the Details sheet; the badge counts filled details.
  Widget _detailsPill(BuildContext context) {
    final colors = context.colors;
    final n = _detailCount;
    return PressScale(
        child: Tappable(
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
        open: _openPill == 'details',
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
    ));
  }

  /// "USD 5.00 at 300 · Change rate" under the amount, for a bank charge in
  /// another currency. A new rate is saved and converts the amount again.
  Widget _foreignLine(BuildContext context, ForeignCharge charge) {
    final colors = context.colors;
    final charged =
        '${charge.currency} ${NumberFormat('#,##0.00').format(charge.amount)}';
    final rate = charge.rate;
    final what = rate == null
        ? 'Charged $charged'
        : '$charged at ${NumberFormat('#,##0.######').format(rate)}';
    const action = 'Change rate';
    return Tappable(
      label: '$what. $action',
      minSize: 44,
      radius: AppRadius.md,
      onTap: _changeRate,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Row(children: [
          Icon(Symbols.currency_exchange_rounded,
              size: 18, color: colors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(what,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyMedium
                    .copyWith(color: colors.textSecondary)),
          ),
          const SizedBox(width: 8),
          Text(action,
              style: AppTypography.labelLarge.copyWith(color: colors.lavender)),
        ]),
      ),
    );
  }

  Future<void> _changeRate() async {
    final charge = _foreign;
    if (charge == null) return;
    final rate = await askFxRate(context, charge);
    if (rate == null || !mounted) return;
    final next = charge.withRate(rate);
    final before = charge.converted;
    final after = next.converted;
    setState(() {
      _foreign = next;
      // Reconvert only an amount the user has not typed over.
      final untouched =
          before != null && double.tryParse(_amount.text.trim()) == before;
      if (after != null && untouched) _amount.text = _amountText(after);
    });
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
}
