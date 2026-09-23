import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Soft radial purple glow behind a screen's content.
///
/// Home gets a drifting one (+20 / −15px over 16s); everywhere else it is
/// static. Opacity stays around .06–.10 so nothing on top of it loses contrast,
/// and the drift stops entirely under reduced motion.
class AmbientOrb extends StatefulWidget {
  const AmbientOrb({
    super.key,
    this.diameter = 440,
    this.left,
    this.top,
    this.right,
    this.opacity = 0.6,
    this.drift = false,
    this.color,
  });

  final double diameter;
  final double? left;
  final double? top;
  final double? right;

  /// Opacity of the gradient itself; the gradient already fades to nothing.
  final double opacity;
  final bool drift;
  final Color? color;

  @override
  State<AmbientOrb> createState() => _AmbientOrbState();
}

class _AmbientOrbState extends State<AmbientOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );

  @override
  void initState() {
    super.initState();
    if (widget.drift) _ctrl.repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = widget.color ?? colors.primary;
    final reduced = MediaQuery.disableAnimationsOf(context);

    final orb = IgnorePointer(
      child: Opacity(
        opacity: widget.opacity,
        child: Container(
          width: widget.diameter,
          height: widget.diameter,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                tone.withValues(alpha: colors.isDark ? 0.40 : 0.14),
                tone.withValues(alpha: 0),
              ],
              stops: const [0, 0.66],
            ),
          ),
        ),
      ),
    );

    return Positioned(
      left: widget.left,
      top: widget.top,
      right: widget.right,
      child: RepaintBoundary(
        child: widget.drift && !reduced
            ? AnimatedBuilder(
                animation: _ctrl,
                builder: (context, child) => Transform.translate(
                  offset: Offset(20 * _ctrl.value, -15 * _ctrl.value),
                  child: child,
                ),
                child: orb,
              )
            : orb,
      ),
    );
  }
}
