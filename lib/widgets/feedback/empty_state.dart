import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'app_button.dart';

/// Empty state built from the app's own shapes: two ghost rows around one real
/// row, with a gradient add-orb floating at the edge. Title 24/600 Geist,
/// muted subtitle, full-width gradient action.
///
/// The orb bobs ±4px over 4s; the whole thing appears instantly when the OS
/// asks for reduced motion.
class EmptyState extends StatefulWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState> with TickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: AppMotion.premium,
  );
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  late final Animation<double> _fade =
      CurvedAnimation(parent: _enter, curve: AppMotion.standard);
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.1),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _enter, curve: AppMotion.entrance));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _enter.value = 1;
      _bob.stop();
    } else {
      if (!_enter.isAnimating && _enter.value == 0) _enter.forward();
      if (!_bob.isAnimating) _bob.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.huge, vertical: 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Illustration(icon: widget.icon, bob: _bob),
              const SizedBox(height: AppSpacing.xxl),
              Text(
                widget.title,
                textAlign: TextAlign.center,
                style: AppTypography.titleLarge
                    .copyWith(fontSize: 24, color: colors.textPrimary),
              ),
              if (widget.subtitle != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  widget.subtitle!,
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyLarge.copyWith(
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                      color: colors.textSecondary),
                ),
              ],
              if (widget.actionLabel != null && widget.onAction != null) ...[
                const SizedBox(height: AppSpacing.xxl),
                SizedBox(
                  width: 220,
                  child: AppButton(
                    label: widget.actionLabel!,
                    onPressed: widget.onAction,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.icon, required this.bob});

  final IconData icon;
  final AnimationController bob;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      width: 220,
      height: 190,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      colors.primary
                          .withValues(alpha: colors.isDark ? 0.30 : 0.12),
                      colors.primary.withValues(alpha: 0),
                    ],
                    stops: const [0, 0.62],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            top: 18,
            child: _ghostRow(colors),
          ),
          Positioned(
            left: 8,
            right: 8,
            top: 72,
            child: Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.button),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: colors.surfaceVariant,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: _pip(colors, height: 8)),
                  const SizedBox(width: 12),
                  SizedBox(width: 40, child: _pip(colors, height: 8)),
                ],
              ),
            ),
          ),
          Positioned(left: 20, right: 20, top: 130, child: _ghostRow(colors)),
          Positioned(
            right: -2,
            top: 52,
            child: AnimatedBuilder(
              animation: bob,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, -4 + 8 * bob.value),
                child: child,
              ),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: colors.pillGradient,
                  boxShadow:
                      AppShadows.glow(colors.primary.withValues(alpha: 0.9)),
                ),
                child: Icon(icon, size: 20, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ghostRow(AppColors colors) => Container(
        height: 46,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(
              color: colors.border,
              width: 1.5,
              strokeAlign: BorderSide.strokeAlignInside),
        ),
      );

  Widget _pip(AppColors colors, {required double height}) => Container(
        height: height,
        decoration: BoxDecoration(
          color: colors.surfaceVariant,
          borderRadius: BorderRadius.circular(height / 2),
        ),
      );
}

/// "No results" / error twin of [EmptyState] with a retry action.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    this.title = 'Something went wrong',
    required this.message,
    this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Symbols.refresh_rounded,
        title: title,
        subtitle: message,
        actionLabel: onRetry == null ? null : 'Try again',
        onAction: onRetry,
      );
}
