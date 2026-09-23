import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../brand_mark.dart';

/// Auth screens open on the app's own background with a purple bloom behind the
/// top of the page — no banner. The mark sits in a small card, then a large
/// Geist headline and a muted line of copy.
class AuthHeader extends StatefulWidget {
  const AuthHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.onBack,
  });

  final String title;
  final String subtitle;

  /// Shows a circular back button above the mark (register / reset).
  final VoidCallback? onBack;

  @override
  State<AuthHeader> createState() => _AuthHeaderState();
}

class _AuthHeaderState extends State<AuthHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: AppMotion.premium,
  );
  late final Animation<double> _fade =
      CurvedAnimation(parent: _ctrl, curve: AppMotion.standard);
  late final Animation<double> _scale =
      Tween<double>(begin: 0.92, end: 1).animate(_fade);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ctrl.value = 1;
    } else if (!_ctrl.isAnimating && _ctrl.value == 0) {
      _ctrl.forward();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            alignment: Alignment.centerLeft,
            child: const BrandMark(size: 56),
          ),
        ),
        const SizedBox(height: 36),
        Semantics(
          header: true,
          child: Text(
            widget.title,
            style: AppTypography.displayLarge
                .copyWith(fontSize: 40, color: colors.textPrimary),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          widget.subtitle,
          style: AppTypography.bodyLarge.copyWith(
              fontWeight: FontWeight.w400, color: colors.textSecondary),
        ),
      ],
    );
  }
}

/// The purple bloom the auth screens sit under. Drop it into a `Stack`.
class AuthOrb extends StatelessWidget {
  const AuthOrb({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Positioned(
      top: -160,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Center(
          child: Container(
            width: 480,
            height: 400,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  colors.primary
                      .withValues(alpha: colors.isDark ? 0.35 : 0.14),
                  colors.primary.withValues(alpha: 0),
                ],
                stops: const [0, 0.65],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
