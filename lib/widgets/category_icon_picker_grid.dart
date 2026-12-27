import 'package:flutter/material.dart';

import '../models/custom_bank.dart' show isOwnPicture;
import '../theme/app_colors.dart';
import 'feedback/tappable.dart';
import '../theme/app_spacing.dart';
import '../utils/constants.dart';
import 'inputs/own_picture.dart';

/// Icon grid for category dialogs. When the keyboard is open, height is limited
/// so several full rows stay on screen; remaining icons scroll inside the grid.
class CategoryIconPickerGrid extends StatelessWidget {
  const CategoryIconPickerGrid({
    super.key,
    required this.selectedIcon,
    required this.selectedColor,
    required this.onIconSelected,
  });

  final String selectedIcon;
  final int selectedColor;
  final ValueChanged<String> onIconSelected;

  static const int _crossAxisCount = 6;
  static const double _mainAxisSpacing = 10;
  static const double _crossAxisSpacing = 10;

  /// Rows visible when IME is open (scroll inside grid for the rest).
  static const int _rowsWhenKeyboardOpen = 4;

  /// Extra px so rows are not clipped by subpixel / padding rounding.
  static const double _keyboardViewportHeightBuffer = 12;

  double _gridCrossExtent(double? maxWidth, BuildContext context) {
    var w = maxWidth ?? 0;
    if (!w.isFinite || w <= 0) {
      final screenW = MediaQuery.sizeOf(context).width;
      // Dialog: horizontal insetPadding ~24*2 + dialog padding ~24*2
      w = (screenW - 96).clamp(200.0, screenW);
    }
    return (w - (_crossAxisCount - 1) * _crossAxisSpacing) / _crossAxisCount;
  }

  @override
  Widget build(BuildContext context) {
    final imeOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Square cells: main-axis extent must match cross-axis cell width.
        final cellExtent = _gridCrossExtent(constraints.maxWidth, context);
        final clampHeight = _rowsWhenKeyboardOpen * cellExtent +
            (_rowsWhenKeyboardOpen - 1) * _mainAxisSpacing +
            _keyboardViewportHeightBuffer;

        // First the way to use a picture, then the one in use, then the pool.
        final keys = [
          null,
          if (isOwnPicture(selectedIcon)) selectedIcon,
          ...kIconPool.keys,
        ];

        final gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: _crossAxisCount,
          mainAxisSpacing: _mainAxisSpacing,
          crossAxisSpacing: _crossAxisSpacing,
          mainAxisExtent: cellExtent,
        );

        Widget grid = GridView.builder(
          padding: EdgeInsets.zero,
          gridDelegate: gridDelegate,
          itemCount: keys.length,
          shrinkWrap: !imeOpen,
          physics: imeOpen
              ? const ClampingScrollPhysics()
              : const NeverScrollableScrollPhysics(),
          itemBuilder: (context, index) {
            final key = keys[index];
            if (key == null) return OwnPictureTile(onPicked: onIconSelected);
            final icon = getCategoryIcon(key);
            final isActive = key == selectedIcon;
            final colors = context.colors;
            // Same tile as the add sheet's category grid, in the colour being
            // picked: a wash with the glyph in that tone; the selection
            // doubles the wash and adds a ring.
            final tone = colors.categoryTone(Color(selectedColor));
            return Tappable(
              label: isOwnPicture(key)
                  ? 'Your own picture'
                  : key.replaceAll('_', ' '),
              selected: isActive,
              onTap: () => onIconSelected(key),
              child: AnimatedContainer(
                width: double.infinity,
                height: double.infinity,
                duration: AppMotion.of(context, AppMotion.fast),
                curve: AppMotion.standard,
                decoration: BoxDecoration(
                  color: tone.withValues(
                      alpha: isActive
                          ? (colors.isDark ? 0.26 : 0.18)
                          : (colors.isDark ? 0.14 : 0.09)),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: isActive
                      ? Border.all(
                          color: tone.withValues(alpha: 0.7), width: 1.5)
                      : null,
                ),
                child: Center(
                    child: categoryArt(context, icon, 28) ??
                        Icon(icon, size: 24, fill: 1, color: tone)),
              ),
            );
          },
        );

        if (imeOpen) {
          return SizedBox(height: clampHeight, child: grid);
        }
        return grid;
      },
    );
  }
}
