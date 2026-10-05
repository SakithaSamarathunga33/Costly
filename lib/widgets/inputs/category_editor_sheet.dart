import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../category_icon_picker_grid.dart';
import '../feedback/app_button.dart';
import '../feedback/tappable.dart';
import '../layout/app_bottom_sheet.dart';
import '../money/category_icon.dart';
import 'app_text_field.dart';
import 'custom_colour_sheet.dart';
import 'package:material_symbols_icons/symbols.dart';

class CategoryEditorResult {
  const CategoryEditorResult(
      {required this.name,
      required this.iconKey,
      required this.colorValue,
      this.amount});
  final String name;
  final String iconKey;
  final int colorValue;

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
}) async {
  final draft = ValueNotifier<CategoryEditorResult>(CategoryEditorResult(
    name: initialName.trim(),
    iconKey: initialIconKey,
    colorValue: initialColorValue ?? kColorPool.first,
    amount: initialAmount,
  ));
  final result = await showAppBottomSheet<CategoryEditorResult>(
    context,
    title: title,
    child: _CategoryEditorBody(
        draft: draft,
        initialName: initialName,
        amountLabel: amountLabel,
        initialAmount: initialAmount,
        nameEditable: nameEditable),
    action: ValueListenableBuilder<CategoryEditorResult>(
      valueListenable: draft,
      builder: (ctx, d, _) => AppButton(
        label: submitLabel,
        onPressed: d.name.isEmpty ? null : () => Navigator.of(ctx).pop(d),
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
      this.nameEditable = true});

  final ValueNotifier<CategoryEditorResult> draft;
  final String initialName;

  /// False for a built-in category: transactions key on its name.
  final bool nameEditable;
  final String? amountLabel;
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

  @override
  void initState() {
    super.initState();
    _name.addListener(_sync);
    _amount.addListener(_sync);
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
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
              hint: 'Category name',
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
