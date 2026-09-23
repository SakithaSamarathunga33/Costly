import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

class SegmentOption<T> {
  const SegmentOption(this.value, this.label, {this.icon, this.iconColor});
  final T value;
  final String label;
  final IconData? icon;

  /// Tints the icon only on the selected segment (expense red / income green).
  final Color? iconColor;
}

/// Segmented control from the design: an inset track (r16, 1px border, 4px
/// padding) with a raised surface thumb (r12) that slides between segments.
/// Selected text is foreground/600 — the brand colour is reserved for the
/// gradient elements.
class SegmentedToggle<T> extends StatelessWidget {
  const SegmentedToggle({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.height = 48,
  });

  final List<SegmentOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final n = options.length;
    final index = options.indexWhere((o) => o.value == value).clamp(0, n - 1);
    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.isDark ? colors.background : colors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppRadius.button),
        border: Border.all(color: colors.border),
      ),
      // StackFit.expand, or the label row keeps its intrinsic height and the
      // Stack's default topStart alignment pins the text to the top edge.
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            duration: AppMotion.of(context, AppMotion.smooth),
            curve: AppMotion.morph,
            alignment:
                n == 1 ? Alignment.center : Alignment(-1 + 2 * index / (n - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.isDark ? colors.surfaceVariant : colors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  boxShadow: [
                    BoxShadow(
                      color: colors.isDark
                          ? const Color(0x80000000)
                          : colors.primary.withValues(alpha: 0.18),
                      blurRadius: 12,
                      spreadRadius: -4,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final o in options)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: o.value == value,
                    label: o.label,
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (o.value == value) return;
                        HapticFeedback.selectionClick();
                        onChanged(o.value);
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (o.icon != null) ...[
                            Icon(
                              o.icon,
                              size: 16,
                              color: o.value == value
                                  ? (o.iconColor ?? colors.textPrimary)
                                  : colors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              o.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelMedium.copyWith(
                                fontSize: 14,
                                fontWeight: o.value == value
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: o.value == value
                                    ? colors.textPrimary
                                    : colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
