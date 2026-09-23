import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// Filter chips: 36px r12 pills on the secondary surface. The selected one
/// takes a 26% brand wash with a 70% brand border and a check glyph, so it
/// reads as chosen without a solid fill.
class FilterChipRow extends StatelessWidget {
  const FilterChipRow({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    this.trailing = const [],
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Extra non-selecting chips after the main set (e.g. "Category ▾").
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: AppFilterChip(
                label: labels[i],
                selected: i == selectedIndex,
                onTap: () => onSelected(i),
              ),
            ),
          ...trailing,
        ],
      ),
    );
  }
}

/// One filter chip. Also used standalone by the filter sheet's category and
/// date-range groups.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.showCheck = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool showCheck;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          height: 44,
          child: Center(
            child: AnimatedScale(
              scale: selected ? 1 : 0.98,
              duration: AppMotion.of(context, AppMotion.fast),
              child: AnimatedContainer(
                duration: AppMotion.of(context, AppMotion.fast),
                height: 36,
                padding: EdgeInsets.only(
                    left: selected && showCheck ? 10 : 14, right: 14),
                decoration: BoxDecoration(
                  color: selected
                      ? colors.primary.withValues(alpha: 0.26)
                      : colors.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: selected
                      ? Border.all(
                          color: colors.primary.withValues(alpha: 0.7))
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selected && showCheck) ...[
                      Icon(Symbols.check_rounded,
                          size: 14, color: colors.lavender),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      label,
                      style: AppTypography.labelMedium.copyWith(
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected
                            ? colors.textPrimary
                            : colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Chip that opens a picker ("Category ▾", "Date range ▾").
class FilterDropdownChip extends StatelessWidget {
  const FilterDropdownChip({
    super.key,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                height: 36,
                padding: const EdgeInsets.only(left: 14, right: 10),
                decoration: BoxDecoration(
                  color: active
                      ? colors.primary.withValues(alpha: 0.26)
                      : colors.surfaceVariant,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: active
                      ? Border.all(
                          color: colors.primary.withValues(alpha: 0.7))
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: AppTypography.labelMedium.copyWith(
                        fontWeight:
                            active ? FontWeight.w600 : FontWeight.w400,
                        color: active
                            ? colors.textPrimary
                            : colors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Symbols.keyboard_arrow_down_rounded,
                        size: 16,
                        color:
                            active ? colors.lavender : colors.textSecondary),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
