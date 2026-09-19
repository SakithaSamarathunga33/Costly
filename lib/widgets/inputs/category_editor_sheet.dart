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
}) {
  return showAppBottomSheet<CategoryEditorResult>(
    context,
    title: title,
    child: _CategoryEditorBody(
      submitLabel: submitLabel,
      initialName: initialName,
      initialIconKey: initialIconKey,
      initialColorValue: initialColorValue ?? kColorPool.first,
    ),
  );
}

class _CategoryEditorBody extends StatefulWidget {
  const _CategoryEditorBody({
    required this.submitLabel,
    required this.initialName,
    required this.initialIconKey,
    required this.initialColorValue,
  });

  final String submitLabel;
  final String initialName;
  final String initialIconKey;
  final int initialColorValue;

  @override
  State<_CategoryEditorBody> createState() => _CategoryEditorBodyState();
}

class _CategoryEditorBodyState extends State<_CategoryEditorBody> {
  late final TextEditingController _name = TextEditingController(text: widget.initialName);
  late String _iconKey = widget.initialIconKey;
  late int _colorValue = widget.initialColorValue;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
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
                  color: name.isEmpty ? colors.textDisabled : colors.textPrimary,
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
                onTap: () => setState(() => _colorValue = c),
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
                      child: c == _colorValue ? Icon(Icons.check, color: colors.surface, size: 16) : null,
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
          onIconSelected: (key) => setState(() => _iconKey = key),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
          label: widget.submitLabel,
          onPressed: name.isEmpty
              ? null
              : () => Navigator.of(context).pop(
                    CategoryEditorResult(name: name, iconKey: _iconKey, colorValue: _colorValue),
                  ),
        ),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }
}
