import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../feedback/tappable.dart';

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
/// one takes the brand tint and a lavender ring; the rest stay
/// on the secondary surface. Last item opens the category editor.
///
/// [wrap] lays the same cells out as the add sheet's five-column grid of
/// wide tiles washed in each category's own tone.
class CategorySelector extends StatelessWidget {
  const CategorySelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.onAddNew,
    this.onLongPressCustom,
    this.onEditCustom,
    this.onDeleteCustom,
    this.wrap = false,
  });

  /// Lay the cells out as a wrapped grid instead of a horizontal strip.
  final bool wrap;

  final List<CategoryOption> options;
  final String? selected;
  final ValueChanged<String> onSelected;
  final VoidCallback? onAddNew;
  final ValueChanged<CategoryOption>? onLongPressCustom;

  /// Edit / Delete as screen-reader actions on custom cells (long press is
  /// not discoverable without sight).
  final ValueChanged<CategoryOption>? onEditCustom;
  final ValueChanged<CategoryOption>? onDeleteCustom;

  @override
  Widget build(BuildContext context) {
    final cells = <Widget>[
      for (final o in options)
        _Cell(
          // Keyed by name: a cell's pop and press follow its category when
          // the list changes (the Expense / Income switch).
          key: ValueKey(o.name),
          icon: o.icon,
          tone: o.color,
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
          expand: wrap,
          actions: o.isCustom
              ? {
                  if (onEditCustom != null)
                    const CustomSemanticsAction(label: 'Edit'): () =>
                        onEditCustom!(o),
                  if (onDeleteCustom != null)
                    const CustomSemanticsAction(label: 'Delete'): () =>
                        onDeleteCustom!(o),
                }
              : null,
        ),
      if (onAddNew != null)
        _Cell(
          icon: Symbols.add_rounded,
          label: 'New',
          active: false,
          dashed: true,
          expand: wrap,
          onTap: onAddNew!,
        ),
    ];
    // Grid: always four equal columns that fill the width, so no gap is left
    // at the end of a row; the parent scrolls. Each row grows with the label's
    // text scale on its own.
    if (wrap) {
      const columns = 4;
      return Column(
        children: [
          for (var i = 0; i < cells.length; i += columns) ...[
            if (i > 0) const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var j = i; j < i + columns; j++)
                  Expanded(
                    child: j < cells.length
                        ? Center(child: cells[j])
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ],
        ],
      );
    }
    // 86 at 1x: 52 tile + 7 gap + one label line, with room to spare. The
    // label grows with the text scale, so the strip must too.
    return SizedBox(
      height: 70 + MediaQuery.textScalerOf(context).scale(16),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        children: cells,
      ),
    );
  }
}

class _Cell extends StatefulWidget {
  const _Cell({
    super.key,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.onLongPress,
    this.actions,
    this.dashed = false,
    this.logoAsset,
    this.expand = false,
    this.tone,
  });

  /// Stored (Midnight) category colour; grid tiles wash in it.
  final Color? tone;

  final Map<CustomSemanticsAction, VoidCallback>? actions;

  final IconData icon;
  final String? logoAsset;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool dashed;

  /// Fill the grid column instead of the strip's fixed 68px.
  final bool expand;

  @override
  State<_Cell> createState() => _CellState();
}

/// A grid tile presses in to .96 under the finger; becoming the selection
/// pops its art (1 → 1.12 → 1, Qalta's active icon) and drops a check badge
/// on its corner (Honk's picker). Reduced motion keeps the badge, no motion.
class _CellState extends State<_Cell> with SingleTickerProviderStateMixin {
  late final AnimationController _pop =
      AnimationController(vsync: this, duration: AppMotion.normal);
  bool _down = false;

  @override
  void didUpdateWidget(covariant _Cell old) {
    super.didUpdateWidget(old);
    if (widget.expand &&
        widget.logoAsset == null &&
        widget.active &&
        !old.active &&
        !MediaQuery.disableAnimationsOf(context)) {
      _pop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  /// Wide r16 tile: the category tone at 12% with the glyph in that tone;
  /// selected doubles the wash, adds a violet ring and a check badge.
  Widget _gridTile(BuildContext context) {
    final colors = context.colors;
    final _Cell(:dashed, :tone, :active, :icon) = widget;
    final ink = dashed || tone == null
        ? colors.textSecondary
        : colors.categoryTone(tone);
    return AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.smooth),
      curve: AppMotion.standard,
      height: 60,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: dashed
            ? null
            : ink.withValues(
                alpha: active
                    ? (colors.isDark ? 0.26 : 0.18)
                    : (colors.isDark ? 0.14 : 0.09)),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: dashed
            ? Border.all(color: colors.border, width: 1.5)
            : active
                ? Border.all(color: colors.lavender, width: 2)
                : null,
      ),
      child: Center(
        child: AnimatedBuilder(
          animation: _pop,
          builder: (context, child) => Transform.scale(
            scale: 1 +
                0.12 *
                    math.sin(
                        math.pi * AppMotion.standard.transform(_pop.value)),
            child: child,
          ),
          child: categoryArt(context, icon, 36) ??
              Icon(icon, size: 28, fill: 1, color: ink),
        ),
      ),
    );
  }

  /// Lavender disc with a check on the selected tile's corner; scales in
  /// from .6 with a fade, never from nothing.
  Widget _checkBadge(BuildContext context) {
    final colors = context.colors;
    final d = AppMotion.of(context, AppMotion.fast);
    return Positioned(
      top: -4,
      right: 2,
      child: ExcludeSemantics(
        child: AnimatedOpacity(
          opacity: widget.active ? 1 : 0,
          duration: d,
          curve: AppMotion.standard,
          child: AnimatedScale(
            scale: widget.active ? 1 : 0.6,
            duration: d,
            curve: AppMotion.standard,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: colors.lavender,
                shape: BoxShape.circle,
                border: Border.all(color: colors.surface, width: 2),
              ),
              child: Icon(Symbols.check_rounded,
                  size: 12, weight: 700, color: colors.surface),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final _Cell(
      :active,
      :label,
      :onTap,
      :onLongPress,
      :actions,
      :expand,
      :logoAsset,
      :dashed,
      :icon,
    ) = widget;
    final grid = expand && logoAsset == null;
    return Tappable(
      selected: active,
      label: label,
      onTap: onTap,
      onLongPress: onLongPress,
      customActions: actions,
      // Raw pointer events: in the form's scroll view a tap-down waits out
      // the drag recogniser, so a quick tap would never show the press.
      child: Listener(
        onPointerDown: grid ? (_) => _press(true) : null,
        onPointerUp: grid ? (_) => _press(false) : null,
        onPointerCancel: grid ? (_) => _press(false) : null,
        child: SizedBox(
          width: expand ? double.infinity : 68,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (grid)
                AnimatedScale(
                  scale: _down && !MediaQuery.disableAnimationsOf(context)
                      ? 0.96
                      : 1,
                  duration: AppMotion.of(context, AppMotion.fast),
                  curve: AppMotion.standard,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [_gridTile(context), _checkBadge(context)],
                  ),
                )
              else
                // Scales .94 -> 1 into the tint as it becomes the selection.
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
                          ? colors.primaryContainer
                          : colors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      // A logo keeps its own colours, so selection shows as a
                      // ring around it instead of the gradient fill.
                      border: dashed
                          ? Border.all(color: colors.border, width: 1.5)
                          : active
                              ? Border.all(color: colors.lavender, width: 2)
                              : null,
                    ),
                    child: logoAsset != null
                        ? Padding(
                            padding: EdgeInsets.all(active ? 2 : 0),
                            child: ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.md - 2),
                              child: Image.asset(logoAsset, fit: BoxFit.cover),
                            ),
                          )
                        : Center(
                            child: categoryArt(context, icon, 28) ??
                                Icon(
                                  icon,
                                  size: 22,
                                  color: active
                                      ? colors.lavender
                                      : colors.textSecondary,
                                ),
                          ),
                  ),
                ),
              SizedBox(height: expand ? 6 : 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall.copyWith(
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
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
