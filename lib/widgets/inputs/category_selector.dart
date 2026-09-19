import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';

class CategoryOption {
  const CategoryOption({
    required this.name,
    required this.iconKey,
    required this.colorValue,
    this.id,
  });

  final String name;
  final String iconKey;
  final int colorValue;
  final String? id;

  bool get isCustom => id != null;
  IconData get icon => getCategoryIcon(iconKey);
  Color get color => Color(colorValue);

  factory CategoryOption.fromMap(Map<String, dynamic> m) => CategoryOption(
        name: m['name'] as String,
        iconKey: m['icon'] as String,
        colorValue: m['color'] as int,
        id: m['id'] as String?,
      );
}

class CategorySelector extends StatelessWidget {
  const CategorySelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.onAddNew,
    this.onLongPressCustom,
  });

  final List<CategoryOption> options;
  final String? selected;
  final ValueChanged<String> onSelected;
  final VoidCallback onAddNew;
  final ValueChanged<CategoryOption>? onLongPressCustom;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final o in options)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelected(o.name),
                onLongPress: o.isCustom && onLongPressCustom != null ? () => onLongPressCustom!(o) : null,
                child: SizedBox(
                  height: 48,
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: o.name == selected ? o.color.withValues(alpha: 0.16) : colors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(color: o.name == selected ? o.color : colors.border, width: 1.5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(o.icon, size: 18, color: o.color),
                          const SizedBox(width: AppSpacing.sm),
                          Text(o.name, style: AppTypography.labelMedium.copyWith(color: colors.textPrimary)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAddNew,
            child: SizedBox(
              height: 48,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(color: colors.primary.withValues(alpha: 0.4), width: 1.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 18, color: colors.primary),
                      const SizedBox(width: AppSpacing.xs),
                      Text('New', style: AppTypography.labelMedium.copyWith(color: colors.primary)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
