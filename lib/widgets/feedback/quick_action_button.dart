import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'tappable.dart';

/// Home quick action: a 52px circle (neutral surface with a hairline, or a
/// wash of [tone] when given) with the glyph and a 12pt label under it.
/// Presses 1 → .96 → 1 with a light impact.
class QuickActionButton extends StatefulWidget {
  const QuickActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.tone,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? tone;

  /// The one primary action in a row (Add Expense): solid brand purple with
  /// a white glyph. Everything else is a soft tint of its tone.
  final bool filled;

  @override
  State<QuickActionButton> createState() => _QuickActionButtonState();
}

class _QuickActionButtonState extends State<QuickActionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: AppMotion.fast,
    lowerBound: 0.96,
    upperBound: 1.0,
    value: 1.0,
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _press(bool down) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    down ? _ctrl.reverse() : _ctrl.forward();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = widget.tone ?? colors.textPrimary;
    return Tappable(
      label: widget.label,
      radius: 20,
      onTapDown: (_) => _press(true),
      onTapUp: (_) => _press(false),
      onTapCancel: () => _press(false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: ScaleTransition(
        scale: _ctrl,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.filled
                    ? colors.primary
                    : widget.tone
                            ?.withValues(alpha: colors.isDark ? 0.13 : 0.11) ??
                        colors.surface
                            .withValues(alpha: colors.isDark ? 0.6 : 1),
                border: widget.filled ? null : Border.all(color: colors.border),
                boxShadow: widget.filled
                    ? [
                        BoxShadow(
                          color: colors.primary.withValues(alpha: 0.35),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : null,
              ),
              child: Center(
                  child: Icon(widget.icon,
                      size: 22,
                      color: widget.filled ? colors.onPrimary : tone)),
            ),
            const SizedBox(height: 6),
            // The label must never widen the cell: at a large text scale a
            // word like "Recurring" is wider than the 60px tile and would
            // push the row past the screen.
            Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTypography.labelMedium
                  .copyWith(fontSize: 12, color: colors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
