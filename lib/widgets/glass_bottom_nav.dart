import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Height (66) + bottom offset (28) + breathing room, so scrollable content can
/// clear the floating bar.
const double kGlassNavClearance = 112;

/// Floating glass nav: five tabs in a 66px pill, blurred card at 72%.
///
/// The active tab expands into a gradient pill carrying icon + label; the other
/// four stay as 46px icon-only targets. The pill is laid out with
/// [AnimatedPositioned] so it slides and widens between tabs instead of
/// popping.
class GlassBottomNav extends StatelessWidget {
  const GlassBottomNav({
    super.key,
    required this.currentIndex,
    this.visible = true,
  });

  final int currentIndex;
  final bool visible;

  static const tabs = [
    (label: 'Home', route: '/home_dashboard', icon: Symbols.home_rounded),
    (
      label: 'Activity',
      route: '/transactions_history',
      icon: Symbols.receipt_long_rounded
    ),
    (label: 'Analytics', route: '/analytics', icon: Symbols.pie_chart_rounded),
    (label: 'Goals', route: '/savings_goals', icon: Symbols.target_rounded),
    (label: 'Profile', route: '/profile', icon: Symbols.person_rounded),
  ];

  static const double _barHeight = 66;
  static const double _itemHeight = 46;
  static const double _iconBox = 46;
  static const double _hPad = 10;

  /// Width of the expanded pill: 16 + icon 20 + gap 8 + label + 16.
  static double _pillWidth(String label, double textScale) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.linear(textScale),
    )..layout();
    return 16 + 20 + 8 + painter.width + 16;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textScale = MediaQuery.textScalerOf(context).scale(1);

    return Positioned(
      left: 18,
      right: 18,
      bottom: 28,
      child: AnimatedSlide(
        duration: AppMotion.of(context, AppMotion.normal),
        curve: AppMotion.standard,
        offset: visible ? Offset.zero : const Offset(0, 1.8),
        // The blur is bounded by its own layer: the tab-switch transition
        // translates this subtree, and without the boundary that re-rasterises
        // the whole page behind it on every frame.
        child: RepaintBoundary(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.nav),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: Container(
                height: _barHeight,
                decoration: BoxDecoration(
                  color: colors.glassSurface,
                  borderRadius: BorderRadius.circular(AppRadius.nav),
                  border: Border.all(color: colors.glassStroke),
                  boxShadow: AppShadows.floating(colors),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final pill =
                        _pillWidth(tabs[currentIndex].label, textScale);
                    final inner = constraints.maxWidth - _hPad * 2;
                    // Four icon targets plus the pill, evenly spaced.
                    final gap =
                        ((inner - pill - _iconBox * 4) / 4).clamp(0.0, 40.0);

                    final lefts = <double>[];
                    var x = _hPad;
                    for (var i = 0; i < tabs.length; i++) {
                      lefts.add(x);
                      x += (i == currentIndex ? pill : _iconBox) + gap;
                    }

                    return Stack(
                      children: [
                        for (var i = 0; i < tabs.length; i++)
                          AnimatedPositioned(
                            duration: AppMotion.of(context, AppMotion.smooth),
                            curve: AppMotion.morph,
                            left: lefts[i],
                            top: (_barHeight - _itemHeight) / 2,
                            width: i == currentIndex ? pill : _iconBox,
                            height: _itemHeight,
                            child: _Tab(
                              index: i,
                              active: i == currentIndex,
                              colors: colors,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.index,
    required this.active,
    required this.colors,
  });

  final int index;
  final bool active;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final tab = GlassBottomNav.tabs[index];
    final d = AppMotion.of(context, AppMotion.smooth);

    return Semantics(
      button: true,
      selected: active,
      label: tab.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: active
            ? null
            : () {
                HapticFeedback.selectionClick();
                Navigator.pushReplacementNamed(context, tab.route);
              },
        child: AnimatedContainer(
          duration: d,
          curve: AppMotion.morph,
          decoration: BoxDecoration(
            gradient: active ? colors.pillGradient : null,
            borderRadius: BorderRadius.circular(23),
            boxShadow: active
                ? AppShadows.glow(colors.primary.withValues(alpha: 0.8))
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Material Symbols carries outline vs filled on the `fill` axis,
              // so the glyph solidifies instead of swapping constants.
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: active ? 1 : 0),
                duration: d,
                curve: AppMotion.standard,
                builder: (context, fill, _) => Icon(
                  tab.icon,
                  size: active ? 20 : 22,
                  fill: fill,
                  weight: 500,
                  opticalSize: 24,
                  color: active ? Colors.white : colors.textSecondary,
                ),
              ),
              if (active) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    tab.label,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    softWrap: false,
                    style: AppTypography.labelMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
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
