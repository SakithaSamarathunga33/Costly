import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Round gradient "add" button used by list screens (activity, goals, debts,
/// recurring). 60dp with a purple glow and an inset top highlight; presses to
/// .92 with a light impact.
class AppFab extends StatefulWidget {
  const AppFab({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Symbols.add_rounded,
    this.size = 60,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData icon;
  final double size;

  @override
  State<AppFab> createState() => _AppFabState();
}

class _AppFabState extends State<AppFab> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: AppMotion.fast,
    lowerBound: 0.92,
    upperBound: 1.0,
    value: 1.0,
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _press() {
    if (!MediaQuery.disableAnimationsOf(context)) _ctrl.reverse();
  }

  void _release() {
    if (!MediaQuery.disableAnimationsOf(context)) _ctrl.forward();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(),
        onTapUp: (_) => _release(),
        onTapCancel: _release,
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onPressed();
        },
        child: ScaleTransition(
          scale: _ctrl,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: colors.pillGradient,
              boxShadow: [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.9),
                  blurRadius: 32,
                  spreadRadius: -8,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Icon(widget.icon,
                color: Colors.white, size: widget.size * 0.43),
          ),
        ),
      ),
    );
  }
}
