import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Filter chips: pill shape, 13/600; selected = solid primary, else bordered surface.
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
    final colors = context.colors;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                button: true,
                selected: i == selectedIndex,
                excludeSemantics: true,
                label: labels[i],
                child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelected(i),
                child: SizedBox(
                  height: 48,
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      decoration: BoxDecoration(
                        color: i == selectedIndex ? colors.primary : colors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(color: i == selectedIndex ? colors.primary : colors.borderStrong),
                      ),
                      child: Text(
                        labels[i],
                        style: AppTypography.labelMedium.copyWith(
                          color: i == selectedIndex ? colors.onPrimary : colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              )),
            ),
          ...trailing,
        ],
      ),
    );
  }
}

/// Bordered chip used for filter dropdown triggers ("Category ▾", "Date range ▾").
class FilterDropdownChip extends StatelessWidget {
  const FilterDropdownChip({super.key, required this.label, required this.onTap, this.active = false});

  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: active ? colors.primaryContainer : colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(color: active ? colors.primary : colors.borderStrong),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: AppTypography.labelMedium.copyWith(color: active ? colors.primary : colors.textSecondary)),
                  const SizedBox(width: 2),
                  Icon(Symbols.arrow_drop_down_rounded, size: 18, color: active ? colors.primary : colors.textSecondary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
