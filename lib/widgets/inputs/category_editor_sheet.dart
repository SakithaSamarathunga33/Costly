import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../category_icon_picker_grid.dart';
import '../feedback/app_button.dart';
import '../layout/app_bottom_sheet.dart';
import '../money/category_icon.dart';
import 'app_text_field.dart';
import 'package:material_symbols_icons/symbols.dart';

class CategoryEditorResult {
  const CategoryEditorResult({required this.name, required this.iconKey, required this.colorValue});
  final String name;
  final String iconKey;
  final int colorValue;
}

Future<CategoryEditorResult?> showCategoryEditorSheet(
  BuildContext context, {
  String title = 'New Category',
  String submitLabel = 'Add Category',
  String initialName = '',
  String initialIconKey = 'restaurant',
  int? initialColorValue,
}) async {
  final draft = ValueNotifier<CategoryEditorResult>(CategoryEditorResult(
    name: initialName.trim(),
    iconKey: initialIconKey,
    colorValue: initialColorValue ?? kColorPool.first,
  ));
  final result = await showAppBottomSheet<CategoryEditorResult>(
    context,
    title: title,
    child: _CategoryEditorBody(draft: draft, initialName: initialName),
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
  const _CategoryEditorBody({required this.draft, required this.initialName});

  final ValueNotifier<CategoryEditorResult> draft;
  final String initialName;

  @override
  State<_CategoryEditorBody> createState() => _CategoryEditorBodyState();
}

class _CategoryEditorBodyState extends State<_CategoryEditorBody> {
  late final TextEditingController _name = TextEditingController(text: widget.initialName);
  late String _iconKey = widget.draft.value.iconKey;
  late int _colorValue = widget.draft.value.colorValue;

  @override
  void initState() {
    super.initState();
    _name.addListener(_sync);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _sync() {
    setState(() {});
    widget.draft.value = CategoryEditorResult(name: _name.text.trim(), iconKey: _iconKey, colorValue: _colorValue);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final name = _name.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CategoryIcon(icon: getCategoryIcon(_iconKey), color: Color(_colorValue), size: 56),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Text(
                name.isEmpty ? 'Preview' : name,
                style: AppTypography.titleMedium.copyWith(
                  color: name.isEmpty ? colors.textSecondary : colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(label: 'Name', controller: _name, hint: 'Category name', autofocus: true),
        const SizedBox(height: AppSpacing.lg),
        Text('Color', style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          children: [
            for (final c in kColorPool)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  _colorValue = c;
                  _sync();
                },
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: c == _colorValue ? Border.all(color: colors.textPrimary, width: 2.5) : null,
                      ),
                      child: c == _colorValue ? Icon(Symbols.check_rounded, color: colors.surface, size: 16) : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Icon', style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
        const SizedBox(height: AppSpacing.sm),
        CategoryIconPickerGrid(
          selectedIcon: _iconKey,
          selectedColor: _colorValue,
          primary: colors.primary,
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
