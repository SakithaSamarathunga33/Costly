import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_animations.dart';
import 'quick_add_sheet.dart';

const double kFloatingNavBarClearance = 110;

/// Design nav: floating pill (h64) — Home · History · [gradient +] · Stats · You.
/// Active tab expands into a tinted pill with label. Dark mode uses glassmorphism.
/// "+" opens the quick-add sheet with a press-scale animation.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar(
      {super.key, required this.currentIndex, this.visible = true});

  final int currentIndex;
  final bool visible;

  static const _tabs = [
    (
      label: 'Home',
      route: '/home_dashboard',
      icon: Icons.home_outlined,
      iconFilled: Icons.home_rounded
    ),
    (
      label: 'History',
      route: '/transactions_history',
      icon: Icons.receipt_long_outlined,
      iconFilled: Icons.receipt_long_rounded
    ),
    (
      label: 'Stats',
      route: '/analytics',
      icon: Icons.insert_chart_outlined_rounded,
      iconFilled: Icons.insert_chart_rounded
    ),
    (
      label: 'You',
      route: '/profile',
      icon: Icons.person_outline_rounded,
      iconFilled: Icons.person_rounded
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;

    return Positioned(
      left: AppSpacing.xl,
      right: AppSpacing.xl,
      bottom: 22,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        offset: visible ? Offset.zero : const Offset(0, 1.6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: BackdropFilter(
            filter: isDark
                ? ImageFilter.blur(sigmaX: 20, sigmaY: 20)
                : ImageFilter.blur(sigmaX: 0, sigmaY: 0),
            child: Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: isDark
                    ? colors.surface.withValues(alpha: 0.75)
                    : colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(
                  color: isDark ? colors.glassStroke : colors.border,
                  width: isDark ? 1 : 1,
                ),
                boxShadow: AppShadows.floating(brightness),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _tab(context, 0),
                  _tab(context, 1),
                  _AddFab(colors: colors, brightness: brightness),
                  _tab(context, 2),
                  _tab(context, 3),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int index) {
    final colors = context.colors;
    final tab = _tabs[index];
    final active = index == currentIndex;
    final d =
        noMotion(context) ? Duration.zero : const Duration(milliseconds: 280);
    return Semantics(
      button: true,
      selected: active,
      label: tab.label,
      child: AnimatedTap(
        pressedScale: active ? 1.0 : 0.9,
        onTap: active
            ? null
            : () => Navigator.pushReplacementNamed(context, tab.route),
        child: AnimatedContainer(
          duration: d,
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: active ? colors.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Icon pops a little as the tab takes over, and the outlined /
              // filled pair cross-fades instead of swapping in one frame.
              AnimatedScale(
                scale: active ? 1.12 : 1.0,
                duration: d,
                curve: Curves.easeOutBack,
                child: AnimatedSwitcher(
                  duration: d,
                  transitionBuilder: (child, anim) => ScaleTransition(
                    scale: anim,
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: Icon(
                    active ? tab.iconFilled : tab.icon,
                    key: ValueKey(active),
                    size: 22,
                    color: active ? colors.primary : colors.textSecondary,
                  ),
                ),
              ),
              // Label widens out of the pill rather than appearing at once.
              AnimatedSize(
                duration: d,
                curve: Curves.easeOutCubic,
                child: active
                    ? Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          tab.label,
                          style: AppTypography.labelMedium
                              .copyWith(color: colors.primary),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Animated gradient FAB at the centre of the nav bar.
class _AddFab extends StatefulWidget {
  const _AddFab({required this.colors, required this.brightness});

  final AppColors colors;
  final Brightness brightness;

  @override
  State<_AddFab> createState() => _AddFabState();
}

class _AddFabState extends State<_AddFab> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
    lowerBound: 0.88,
    upperBound: 1.0,
    value: 1.0,
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onTapDown(_) => _ctrl.reverse();
  void _onTapUp(_) => _ctrl.forward();
  void _onTapCancel() => _ctrl.forward();

  @override
  Widget build(BuildContext context) {
    return Semantics(
        button: true,
        label: 'Add transaction',
        excludeSemantics: true,
        child: GestureDetector(
          onTapDown: _onTapDown,
          onTapUp: _onTapUp,
          onTapCancel: _onTapCancel,
          onTap: () => showQuickAddSheet(context),
          child: ScaleTransition(
            scale: _ctrl,
            child: Container(
              width: 54,
              height: 54,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: widget.colors.heroGradient,
                boxShadow: AppShadows.glow(widget.colors.cardGlow),
              ),
              child:
                  const Icon(Icons.add_rounded, color: Colors.white, size: 28),
            ),
          ),
        ));
  }
}
