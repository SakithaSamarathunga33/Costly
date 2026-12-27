import '../feedback/tappable.dart';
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

  /// Tints the selected segment: icon, label and a wash on the thumb
  /// (expense red / income green).
  final Color? iconColor;
}

/// Segmented control from the design: an inset track (r16, 1px border, 4px
/// padding) with a raised surface thumb (r12) that slides between segments.
/// Selected text is foreground/600 — the brand colour is reserved for the
/// gradient elements. A segment with an [SegmentOption.iconColor] tints the
/// thumb and its label in that colour instead.
class SegmentedToggle<T> extends StatelessWidget {
  const SegmentedToggle({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.height = 48,
    this.filled = false,
  });

  /// A violet pill thumb with white text (every page's own switcher).
  final bool filled;

  final List<SegmentOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final n = options.length;
    final index = options.indexWhere((o) => o.value == value).clamp(0, n - 1);
    final tint = options[index].iconColor;
    final thumb = colors.isDark ? colors.surfaceVariant : colors.surface;
    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.isDark ? colors.background : colors.surfaceVariant,
        borderRadius:
            BorderRadius.circular(filled ? AppRadius.full : AppRadius.button),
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
            alignment: n == 1
                ? Alignment.center
                : Alignment(-1 + 2 * index / (n - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: AnimatedContainer(
                duration: AppMotion.of(context, AppMotion.smooth),
                decoration: BoxDecoration(
                  color: filled
                      ? colors.primary
                      : tint == null
                          ? thumb
                          : Color.alphaBlend(
                              tint.withValues(
                                  alpha: colors.isDark ? 0.16 : 0.08),
                              thumb),
                  border: tint == null
                      ? null
                      : Border.all(
                          color: tint.withValues(alpha: 0.18), width: 1),
                  borderRadius: BorderRadius.circular(
                      filled ? AppRadius.full : AppRadius.sm),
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
                  child: Tappable(
                    selected: o.value == value,
                    label: o.label,
                    radius: AppRadius.md,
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
                            size: 18,
                            // Unselected keeps its hue, dimmed, as in the
                            // design; the label carries the state.
                            color: o.value == value
                                ? (o.iconColor ?? colors.textPrimary)
                                : (o.iconColor ?? colors.textSecondary)
                                    .withValues(
                                        alpha: o.iconColor == null ? 1 : 0.8),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          // Shrinks at large text; "Expen…" says nothing.
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              o.label,
                              maxLines: 1,
                              style: AppTypography.labelMedium.copyWith(
                                fontSize: 14,
                                fontWeight: o.value == value
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: o.value == value
                                    ? (filled
                                        ? Colors.white
                                        : (o.iconColor ?? colors.textPrimary))
                                    : colors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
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
