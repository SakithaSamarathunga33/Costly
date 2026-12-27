import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/custom_bank.dart';
import '../../providers/bank_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/sms_inbox_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../category_icon_picker_grid.dart';
import '../feedback/app_button.dart';
import '../feedback/tappable.dart';
import '../layout/app_bottom_sheet.dart';
import '../../utils/sms_parser.dart' show kSmsBanks;
import '../money/bank_logo.dart';
import '../money/category_icon.dart';
import 'app_text_field.dart';
import 'bank_editor_sheet.dart';
import 'custom_colour_sheet.dart';
import 'package:material_symbols_icons/symbols.dart';

class CategoryEditorResult {
  const CategoryEditorResult(
      {required this.name,
      required this.iconKey,
      required this.colorValue,
      this.amount,
      this.bank,
      this.account});
  final String name;
  final String iconKey;
  final int colorValue;

  /// Only with `bankLinking` (wallets): a `kSmsBanks` key or a `CustomBank`
  /// id, null for cash.
  final String? bank;

  /// Last digits of the account (1-4), only with a [bank].
  final String? account;

  /// Only when the sheet was opened with an `amountLabel` (wallets).
  final double? amount;
}

Future<CategoryEditorResult?> showCategoryEditorSheet(
  BuildContext context, {
  String title = 'New category',
  String submitLabel = 'Add category',
  String initialName = '',
  String initialIconKey = 'restaurant',
  int? initialColorValue,
  String? amountLabel,
  double? initialAmount,
  bool nameEditable = true,
  bool bankLinking = false,
  String? initialBank,
  String? initialAccount,
  bool Function(String name)? nameTaken,
}) async {
  final draft = ValueNotifier<CategoryEditorResult>(CategoryEditorResult(
    name: initialName.trim(),
    iconKey: initialIconKey,
    colorValue: initialColorValue ?? kColorPool.first,
    amount: initialAmount,
    bank: initialBank,
    account: initialAccount,
  ));
  final result = await showAppBottomSheet<CategoryEditorResult>(
    context,
    title: title,
    child: _CategoryEditorBody(
        draft: draft,
        initialName: initialName,
        amountLabel: amountLabel,
        initialAmount: initialAmount,
        nameEditable: nameEditable,
        bankLinking: bankLinking,
        initialBank: initialBank,
        nameTaken: nameTaken),
    action: ValueListenableBuilder<CategoryEditorResult>(
      valueListenable: draft,
      builder: (ctx, d, _) => AppButton(
        label: submitLabel,
        onPressed: d.name.isEmpty || (nameTaken?.call(d.name) ?? false)
            ? null
            : () => Navigator.of(ctx).pop(d),
      ),
    ),
  );
  draft.dispose();
  return result;
}

class _CategoryEditorBody extends StatefulWidget {
  const _CategoryEditorBody(
      {required this.draft,
      required this.initialName,
      this.amountLabel,
      this.initialAmount,
      this.nameEditable = true,
      this.bankLinking = false,
      this.initialBank,
      this.nameTaken});

  /// True when the typed name is already a category: shown inline, and the
  /// sheet's Save stays off.
  final bool Function(String name)? nameTaken;

  final ValueNotifier<CategoryEditorResult> draft;
  final String initialName;

  /// False for a built-in category: transactions key on its name.
  final bool nameEditable;
  final String? amountLabel;

  /// Shows the Bank choice (cash or a bank, plus account digits): wallets.
  final bool bankLinking;
  final String? initialBank;
  final double? initialAmount;

  @override
  State<_CategoryEditorBody> createState() => _CategoryEditorBodyState();
}

class _CategoryEditorBodyState extends State<_CategoryEditorBody> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initialName);
  late final TextEditingController _amount = TextEditingController(
      text: widget.initialAmount == null
          ? ''
          : (widget.initialAmount == widget.initialAmount!.roundToDouble()
              ? widget.initialAmount!.toStringAsFixed(0)
              : widget.initialAmount!.toStringAsFixed(2)));
  late String _iconKey = widget.draft.value.iconKey;
  late int _colorValue = widget.draft.value.colorValue;
  late String? _bank = widget.draft.value.bank;
  late final TextEditingController _account =
      TextEditingController(text: widget.draft.value.account ?? '');

  @override
  void initState() {
    super.initState();
    _name.addListener(_sync);
    _amount.addListener(_sync);
    _account.addListener(_sync);
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _account.dispose();
    super.dispose();
  }

  void _sync() {
    setState(() {});
    widget.draft.value = CategoryEditorResult(
      name: _name.text.trim(),
      iconKey: _iconKey,
      colorValue: _colorValue,
      amount: widget.amountLabel == null
          ? null
          : double.tryParse(_amount.text.trim()) ?? 0,
      bank: _bank,
      account: _bank == null ? null : _accountDigits(),
    );
  }

  /// The last 4 digits typed, or null: only the end of a number is kept, and
  /// fewer than 3 would match other accounts too, so they count as none.
  String? _accountDigits() {
    final d = _account.text.replaceAll(RegExp(r'\D'), '');
    if (d.length < 3) return null;
    return d.length > 4 ? d.substring(d.length - 4) : d;
  }

  void _pickBank(String? bank) {
    // A new wallet named after its bank saves typing; a typed name stays.
    if (bank != null && _name.text.trim().isEmpty) {
      _name.text = kSmsBanks[bank] ??
          context.read<BankProvider>().byId(bank)?.name ??
          '';
    }
    _bank = bank;
    _sync();
  }

  /// Adds a bank of the user's own, or edits the chosen one, and picks it.
  Future<void> _editBank([CustomBank? bank]) async {
    final id = await showBankEditorSheet(context, bank: bank);
    if (!mounted) return;
    if (id != null) return _pickBank(id);
    // Deleted there: back to the wallet's saved bank, unless that was it.
    if (bank != null && context.read<BankProvider>().byId(bank.id) == null) {
      final saved = widget.initialBank;
      _pickBank(saved == bank.id ? null : saved);
    }
  }

  Widget _addBankChoice(AppColors colors) => Tappable(
        label: 'Add your bank',
        onTap: _editBank,
        child: SizedBox(
          width: 76,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(4),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.borderStrong, width: 1.5),
                  ),
                  child: Icon(Symbols.add_rounded, color: colors.lavender),
                ),
              ),
              const SizedBox(height: 4),
              Text('Add yours',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall
                      .copyWith(fontSize: 11, color: colors.textSecondary)),
            ],
          ),
        ),
      );

  Widget _bankChoice(AppColors colors, String? bank) {
    final selected = _bank == bank;
    final label = bank == null ? 'Cash / purse' : bankLabel(context, bank);
    return Tappable(
      label: label,
      selected: selected,
      onTap: () => _pickBank(bank),
      child: SizedBox(
        width: 76,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: selected ? colors.lavender : Colors.transparent,
                    width: 2),
              ),
              child: bank == null
                  ? Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: colors.surfaceVariant,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Symbols.payments_rounded,
                          color: colors.textSecondary),
                    )
                  : BankLogo(bank: bank),
            ),
            const SizedBox(height: 4),
            Text(label,
                maxLines: 3,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color:
                        selected ? colors.textPrimary : colors.textSecondary)),
          ],
        ),
      ),
    );
  }

  /// Eleventh bubble: a rainbow ring that opens the custom colour picker.
  /// Once a colour outside the pool is chosen, its centre shows that colour.
  Widget _customBubble(AppColors colors) {
    final isCustom = !kColorPool.contains(_colorValue);
    final picked = Color(_colorValue);
    return Tappable(
      label: 'Custom colour',
      selected: isCustom,
      radius: 24,
      onTap: () async {
        final value = await showCustomColourSheet(context,
            initial: _colorValue, icon: getCategoryIcon(_iconKey));
        if (value == null || !mounted) return;
        _colorValue = value;
        _sync();
      },
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const SweepGradient(colors: [
            Color(0xFFFF0000),
            Color(0xFFFFFF00),
            Color(0xFF00FF00),
            Color(0xFF00FFFF),
            Color(0xFF0000FF),
            Color(0xFFFF00FF),
            Color(0xFFFF0000),
          ]),
          border: isCustom
              ? Border.all(color: colors.textPrimary, width: 2.5)
              : null,
        ),
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: isCustom ? picked : colors.surface,
            shape: BoxShape.circle,
          ),
          child: Icon(
            isCustom ? Symbols.check_rounded : Symbols.palette_rounded,
            size: 14,
            // A custom pick can be dark, so the check follows its luminance.
            color: !isCustom
                ? colors.textPrimary
                : picked.computeLuminance() > 0.4
                    ? const Color(0xFF1B1922)
                    : Colors.white,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final name = _name.text.trim();
    final own = widget.bankLinking
        ? context.watch<BankProvider>().banks
        : const <CustomBank>[];
    // The built-in banks are Sri Lankan; elsewhere people add their own.
    final sriLanka =
        widget.bankLinking && context.watch<ProfileProvider>().inSriLanka;
    final builtIn =
        sriLanka ? kSmsBanks.keys : kSmsBanks.keys.where((b) => b == _bank);
    final ownBank = own.where((b) => b.id == _bank).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live preview on a card washed in the chosen tone.
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
                colors
                    .categoryTone(Color(_colorValue))
                    .withValues(alpha: colors.isDark ? 0.12 : 0.06),
                colors.surface),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              if (_bank case final bank?)
                BankLogo(bank: bank, size: 56)
              else
                CategoryIcon(
                    icon: getCategoryIcon(_iconKey),
                    color: Color(_colorValue),
                    size: 56),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Text(
                  name.isEmpty ? 'Preview' : name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleMedium.copyWith(
                    color: name.isEmpty
                        ? colors.textSecondary
                        : colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (widget.nameEditable) ...[
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
              label: 'Name',
              controller: _name,
              hint: widget.bankLinking ? 'e.g. Savings' : 'Category name',
              errorText: widget.nameTaken?.call(name) ?? false
                  ? 'You already have a category with this name'
                  : null,
              autofocus: true),
        ],
        if (widget.amountLabel != null) ...[
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            label: widget.amountLabel!,
            controller: _amount,
            hint: '0',
            keyboardType: const TextInputType.numberWithOptions(
                decimal: true, signed: true),
          ),
        ],
        if (widget.bankLinking) ...[
          const SizedBox(height: AppSpacing.lg),
          Text('BANK',
              semanticsLabel: 'Bank',
              style: AppTypography.labelSmall
                  .copyWith(letterSpacing: 1.2, color: colors.textSecondary)),
          const SizedBox(height: 4),
          Text(
              sriLanka && context.watch<SmsInboxProvider>().supported
                  ? 'Shows the bank\'s logo, and lets its SMS alerts go to this '
                      'wallet.'
                  : 'Shows the bank\'s logo on this wallet.',
              style: AppTypography.bodySmall
                  .copyWith(color: colors.textSecondary)),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 4,
            runSpacing: 8,
            children: [
              _bankChoice(colors, null),
              for (final bank in builtIn) _bankChoice(colors, bank),
              for (final bank in own) _bankChoice(colors, bank.id),
              _addBankChoice(colors),
            ],
          ),
          if (ownBank != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: PillButton(
                label: 'Edit ${ownBank.name}',
                tone: colors.lavender,
                onPressed: () => _editBank(ownBank),
              ),
            ),
          ],
          if (_bank != null) ...[
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: 'Account ending (optional)',
              controller: _account,
              hint: 'Last 4 digits, e.g. 2435',
              helperText: 'From the account number, not the card. Needed only '
                  'if you have two accounts at this bank',
              keyboardType: TextInputType.number,
            ),
          ],
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('COLOR',
            semanticsLabel: 'Color',
            style: AppTypography.labelSmall
                .copyWith(letterSpacing: 1.2, color: colors.textSecondary)),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          children: [
            for (final (i, c) in kColorPool.indexed)
              Tappable(
                label: 'Color ${i + 1}',
                selected: c == _colorValue,
                radius: 24,
                onTap: () {
                  _colorValue = c;
                  _sync();
                },
                // A swatch is a fill, not an ink, so it shows the stored
                // vivid tone; glyphs painted in it go through categoryTone.
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Color(c),
                    shape: BoxShape.circle,
                    border: c == _colorValue
                        ? Border.all(color: colors.textPrimary, width: 2.5)
                        : null,
                  ),
                  child: c == _colorValue
                      // Dark ink: white vanishes on amber and sky.
                      ? const Icon(Symbols.check_rounded,
                          color: Color(0xFF1B1922), size: 18)
                      : null,
                ),
              ),
            _customBubble(colors),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('ICON',
            semanticsLabel: 'Icon',
            style: AppTypography.labelSmall
                .copyWith(letterSpacing: 1.2, color: colors.textSecondary)),
        const SizedBox(height: AppSpacing.sm),
        CategoryIconPickerGrid(
          selectedIcon: _iconKey,
          selectedColor: _colorValue,
          onIconSelected: (key) {
            _iconKey = key;
            _sync();
          },
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}
