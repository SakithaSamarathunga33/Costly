import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_animations.dart';
import 'quick_add_sheet.dart';
import 'package:material_symbols_icons/symbols.dart';

const double kFloatingNavBarClearance = 110;

/// Design nav: floating pill (h64) — Home · History · [gradient +] · Stats · You.
/// Active tab expands into a tinted pill with label. Dark mode uses glassmorphism.
/// "+" opens the quick-add sheet with a press-scale animation.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar(
      {super.key, required this.currentIndex, this.visible = true});

  final int currentIndex;
  final bool visible;

  // One icon per tab: Material Symbols carries outlined vs filled on the `fill`
  // axis, so the active state animates instead of swapping two constants.
  static const _tabs = [
    (label: 'Home', route: '/home_dashboard', icon: Symbols.home_rounded),
    (
      label: 'History',
      route: '/transactions_history',
      icon: Symbols.receipt_long_rounded
    ),
    (label: 'Stats', route: '/analytics', icon: Symbols.insert_chart_rounded),
    // No route: this one opens the AppMenuDrawer every host Scaffold carries.
    (label: 'You', route: null, icon: Symbols.person_rounded),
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
        // Only dark mode gets the glass blur. A BackdropFilter forces a
        // saveLayer even at sigma 0, and the bar repaints on every frame of
        // every screen transition, so light mode paid for a blur it never had.
        child: _maybeGlass(
          isDark: isDark,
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
    );
  }

  Widget _maybeGlass({required bool isDark, required Widget child}) {
    if (!isDark) return child;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: child,
      ),
    );
  }

  Widget _tab(BuildContext context, int index) {
    final colors = context.colors;
    final tab = _tabs[index];
    final route = tab.route;
    final active = index == currentIndex;
    final d =
        noMotion(context) ? Duration.zero : const Duration(milliseconds: 280);
    return Semantics(
      button: true,
      selected: active,
      label: tab.label,
      child: AnimatedTap(
        pressedScale: active ? 1.0 : 0.9,
        onTap: route == null
            ? () => Scaffold.of(context).openEndDrawer()
            : active
                ? null
                : () => Navigator.pushReplacementNamed(context, route),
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
              // Icon pops a little as the tab takes over while its `fill` axis
              // runs 0 -> 1, so the outline solidifies rather than swapping.
              AnimatedScale(
                scale: active ? 1.12 : 1.0,
                duration: d,
                curve: Curves.easeOutBack,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: active ? 1 : 0),
                  duration: d,
                  curve: Curves.easeOutCubic,
                  builder: (context, fill, _) => Icon(
                    tab.icon,
                    size: 22,
                    fill: fill,
                    weight: 500,
                    opticalSize: 24,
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
                  const Icon(Symbols.add_rounded, color: Colors.white, size: 28),
            ),
          ),
        ));
  }
}
