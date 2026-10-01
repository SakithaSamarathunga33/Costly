import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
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
    this.logoAsset,
  });

  final String name;
  final String iconKey;
  final int colorValue;
  final String? id;
  final String? logoAsset;

  bool get isCustom => id != null;
  IconData get icon => getCategoryIcon(iconKey);
  Color get color => Color(colorValue);

  factory CategoryOption.fromMap(Map<String, dynamic> m) => CategoryOption(
        name: m['name'] as String,
        iconKey: m['icon'] as String,
        colorValue: m['color'] as int,
        id: m['id'] as String?,
        logoAsset: m['logo'] as String?,
      );
}

/// Horizontal strip of 52px squircles with a label under each. The selected
/// one fills with the brand gradient and lifts on a purple glow; the rest stay
/// on the secondary surface. Last item opens the category editor.
class CategorySelector extends StatelessWidget {
  const CategorySelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.onAddNew,
    this.onLongPressCustom,
  });

  final List<CategoryOption> options;
  final String? selected;
  final ValueChanged<String> onSelected;
  final VoidCallback? onAddNew;
  final ValueChanged<CategoryOption>? onLongPressCustom;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 86,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        children: [
          for (final o in options)
            _Cell(
              icon: o.icon,
              logoAsset: o.logoAsset,
              label: o.name,
              active: o.name == selected,
              onTap: () {
                HapticFeedback.selectionClick();
                onSelected(o.name);
              },
              onLongPress: o.isCustom && onLongPressCustom != null
                  ? () => onLongPressCustom!(o)
                  : null,
            ),
          if (onAddNew != null)
            _Cell(
              icon: Symbols.add_rounded,
              label: 'New',
              active: false,
              dashed: true,
              onTap: onAddNew!,
            ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.onLongPress,
    this.dashed = false,
    this.logoAsset,
  });

  final IconData icon;
  final String? logoAsset;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: active,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: SizedBox(
          width: 68,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Scales .9 -> 1 into the gradient as it becomes the selection.
              AnimatedScale(
                scale: active ? 1 : 0.94,
                duration: AppMotion.of(context, AppMotion.smooth),
                curve: AppMotion.standard,
                child: AnimatedContainer(
                  duration: AppMotion.of(context, AppMotion.smooth),
                  curve: AppMotion.standard,
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: active && logoAsset == null
                        ? null
                        : colors.surfaceVariant,
                    gradient: active && logoAsset == null
                        ? colors.pillGradient
                        : null,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    // A logo keeps its own colours, so selection shows as a
                    // ring around it instead of the gradient fill.
                    border: dashed
                        ? Border.all(color: colors.border, width: 1.5)
                        : logoAsset != null && active
                            ? Border.all(color: colors.lavender, width: 2)
                            : null,
                    boxShadow: active
                        ? AppShadows.glow(
                            colors.primary.withValues(alpha: 0.85))
                        : null,
                  ),
                  child: logoAsset != null
                      ? Padding(
                          padding: EdgeInsets.all(active ? 2 : 0),
                          child: ClipRRect(
                            borderRadius:
                                BorderRadius.circular(AppRadius.md - 2),
                            child: Image.asset(logoAsset!, fit: BoxFit.cover),
                          ),
                        )
                      : Icon(
                          icon,
                          size: 22,
                          color: active ? Colors.white : colors.textSecondary,
                        ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(
                  fontSize: 12,
                  color: active ? colors.textPrimary : colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
