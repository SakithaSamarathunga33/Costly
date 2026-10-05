import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'tappable.dart';

/// Home quick action: a full-width r18 tile washed in [tone] with the glyph in
/// [tone] (lavender by default) and a 13pt label.
/// Presses 1 → .94 → 1 with a light impact.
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
    lowerBound: 0.94,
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
              height: 42,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: widget.filled
                    ? colors.primary
                    : tone.withValues(alpha: colors.isDark ? 0.13 : 0.11),
                borderRadius: BorderRadius.circular(14),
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
