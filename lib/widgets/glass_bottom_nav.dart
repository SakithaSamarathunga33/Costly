import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'feedback/tappable.dart';

/// Height (66) + bottom offset (28) + breathing room, so scrollable content can
/// clear the floating bar.
const double kGlassNavClearance = 112;

/// Floating glass nav: four tabs in a 66px pill, blurred card at 72%.
///
/// The active tab expands into a brand-tint pill carrying icon + label. Switching
/// tabs replays the design's transition: the pill's leading edge runs ahead of
/// its trailing edge so it stretches and settles, a light sweep crosses it, a
/// ring ripples out of the new tab and its glyph pops.
///
/// One bar lives in `MainShell` for the whole session; a tab switch arrives
/// as a new [currentIndex] and animates from [State.didUpdateWidget].
class GlassBottomNav extends StatefulWidget {
  const GlassBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;

  /// Called with the tapped tab's index. The shell owns the switch.
  final ValueChanged<int> onSelect;

  static const tabs = [
    (label: 'Home', icon: Symbols.home_rounded),
    (label: 'Activity', icon: Symbols.receipt_long_rounded),
    (label: 'Analytics', icon: Symbols.pie_chart_rounded),
    (label: 'Profile', icon: Symbols.person_rounded),
  ];

  static const double _barHeight = 66;
  static const double _itemHeight = 48;
  static const double _iconBox = 48;
  static const double _hPad = 10;

  /// The design's `D` is 560ms; on a device that read as lag after the tap,
  /// so the same choreography runs compressed.
  static const Duration _duration = Duration(milliseconds: 380);

  // The two edge curves: whichever edge leads runs on [_lead], the one that
  // trails runs on [_trail], which is what makes the pill stretch.
  static const Curve _lead = Cubic(0.2, 0.9, 0.25, 1);
  static const Curve _trail = Cubic(0.65, 0, 0.25, 1);
  static const Curve _ease = Cubic(0.22, 1, 0.36, 1);

  @override
  State<GlassBottomNav> createState() => _GlassBottomNavState();
}

class _GlassBottomNavState extends State<GlassBottomNav>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: GlassBottomNav._duration,
  );

  /// Where the pill starts this build. Equal to the current index when nothing
  /// changed, in which case no motion plays.
  late int _from;

  @override
  void initState() {
    super.initState();
    _from = widget.currentIndex;
    _ctrl.value = 1;
  }

  @override
  void didUpdateWidget(covariant GlassBottomNav old) {
    super.didUpdateWidget(old);
    if (old.currentIndex != widget.currentIndex) {
      _from = old.currentIndex;
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// Width of the expanded pill (16 + icon 20 + gap 8 + label + 16) and the
  /// scaler its label uses. When the pill would not fit beside the other
  /// three icons (2x text on a narrow phone) the label scales down to the room
  /// there is instead of pushing the last tab out of the bar.
  (double, TextScaler) _pillFit(
      BuildContext context, String label, double barWidth) {
    final scaler = MediaQuery.textScalerOf(context);
    final style =
        AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w600);
    double measure(TextScaler s) => (TextPainter(
          text: TextSpan(text: label, style: style),
          textDirection: TextDirection.ltr,
          textScaler: s,
        )..layout())
            .width;
    const chrome = 16 + 20 + 8 + 16;
    final labelWidth = measure(scaler);
    final room = barWidth -
        GlassBottomNav._hPad * 2 -
        GlassBottomNav._iconBox * (GlassBottomNav.tabs.length - 1) -
        chrome;
    if (labelWidth <= room || labelWidth == 0) {
      return (chrome + labelWidth, scaler);
    }
    final shrink = TextScaler.linear(
        scaler.scale(10) / 10 * (room / labelWidth).clamp(0.3, 1.0));
    return (chrome + measure(shrink), shrink);
  }

  /// Left edge of every tab when [active] is the selected one, plus each width.
  (List<double>, List<double>) _layout(
      double barWidth, List<double> pillWidths, int active) {
    final widths = [
      for (var i = 0; i < GlassBottomNav.tabs.length; i++)
        i == active ? pillWidths[i] : GlassBottomNav._iconBox,
    ];
    final inner = barWidth - GlassBottomNav._hPad * 2;
    final gap = ((inner - widths.reduce((a, b) => a + b)) /
            (GlassBottomNav.tabs.length - 1))
        .clamp(0.0, 40.0);
    final lefts = <double>[];
    var x = GlassBottomNav._hPad;
    for (final w in widths) {
      lefts.add(x);
      x += w + gap;
    }
    return (lefts, widths);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final reduced = MediaQuery.disableAnimationsOf(context);

    return Positioned(
      left: 18,
      right: 18,
      bottom: 28,
      // Capped and centred so the pill does not stretch across a desktop window.
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final fits = [
                for (final t in GlassBottomNav.tabs)
                  _pillFit(context, t.label, constraints.maxWidth),
              ];
              final pillWidths = [for (final f in fits) f.$1];
              final (fromLefts, fromWidths) =
                  _layout(constraints.maxWidth, pillWidths, _from);
              final (toLefts, toWidths) = _layout(
                  constraints.maxWidth, pillWidths, widget.currentIndex);

              return AnimatedBuilder(
                animation: _ctrl,
                builder: (context, _) {
                  final t = reduced ? 1.0 : _ctrl.value;
                  final goingRight = widget.currentIndex > _from;

                  double edge(double a, double b, Curve c) =>
                      a + (b - a) * c.transform(t.clamp(0.0, 1.0));

                  // The leading edge moves on the fast curve, the trailing edge
                  // on the slow one, so the pill stretches before it settles.
                  final left = edge(
                    fromLefts[_from],
                    toLefts[widget.currentIndex],
                    goingRight ? GlassBottomNav._trail : GlassBottomNav._lead,
                  );
                  final right = edge(
                    constraints.maxWidth -
                        (fromLefts[_from] + fromWidths[_from]),
                    constraints.maxWidth -
                        (toLefts[widget.currentIndex] +
                            toWidths[widget.currentIndex]),
                    goingRight ? GlassBottomNav._lead : GlassBottomNav._trail,
                  );

                  return Semantics(
                      container: true,
                      explicitChildNodes: true,
                      label: 'Main navigation',
                      child: SizedBox(
                        height: GlassBottomNav._barHeight,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Glow of the pill spilling under the bar. A BoxShadow
                            // rather than an ImageFiltered twin: the shadow blur is
                            // a cheap analytic mask, the twin re-rasterised a full
                            // gaussian every frame the pill moved.
                            Positioned(
                              left: left,
                              right: right,
                              top: 16,
                              height: GlassBottomNav._itemHeight,
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(23),
                                    boxShadow: [
                                      BoxShadow(
                                        color: colors.primary.withValues(
                                            alpha: colors.isDark ? 0.18 : 0.10),
                                        blurRadius: 36,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.nav),
                              child: BackdropFilter(
                                filter:
                                    ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                                child: Container(
                                  height: GlassBottomNav._barHeight,
                                  decoration: BoxDecoration(
                                    color: colors.glassSurface,
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.nav),
                                    border:
                                        Border.all(color: colors.glassStroke),
                                    boxShadow: AppShadows.floating(colors),
                                  ),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      _Pill(
                                        left: left,
                                        right: right,
                                        progress: t,
                                        colors: colors,
                                      ),
                                      if (!reduced && t < 1)
                                        _Ripple(
                                          center: toLefts[widget.currentIndex] +
                                              toWidths[widget.currentIndex] / 2,
                                          progress: t,
                                          color: colors.lavender,
                                        ),
                                      for (var i = 0;
                                          i < GlassBottomNav.tabs.length;
                                          i++)
                                        Positioned(
                                          left: fromLefts[i] +
                                              (toLefts[i] - fromLefts[i]) *
                                                  GlassBottomNav._ease
                                                      .transform(t),
                                          top: (GlassBottomNav._barHeight -
                                                  GlassBottomNav._itemHeight) /
                                              2,
                                          width: fromWidths[i] +
                                              (toWidths[i] - fromWidths[i]) *
                                                  GlassBottomNav._ease
                                                      .transform(t),
                                          height: GlassBottomNav._itemHeight,
                                          child: _Tab(
                                            index: i,
                                            active: i == widget.currentIndex,
                                            // 0 while the pill is still arriving, 1
                                            // once it has: drives the label reveal
                                            // and the glyph pop.
                                            progress: i == widget.currentIndex
                                                ? t
                                                : (i == _from ? 1 - t : 0),
                                            justArrived:
                                                i == widget.currentIndex &&
                                                    !reduced,
                                            colors: colors,
                                            labelScaler: fits[i].$2,
                                            onSelect: widget.onSelect,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ));
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Gradient pill with the light sweep crossing it.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.left,
    required this.right,
    required this.progress,
    required this.colors,
  });

  final double left;
  final double right;
  final double progress;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    // The sweep runs over the middle of the transition and is done before it
    // ends, so a settled pill is the plain tint.
    const window = Interval(0.35, 0.95, curve: Cubic(0.4, 0, 0.2, 1));
    final sweep = window.transform(progress.clamp(0.0, 1.0));

    return Positioned(
      left: left,
      right: right,
      top: 10,
      height: 46,
      child: IgnorePointer(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(23),
            ),
            child: sweep <= 0 || sweep >= 1
                ? null
                : FractionallySizedBox(
                    widthFactor: 0.6,
                    heightFactor: 1,
                    alignment: Alignment(-1.2 + 3.8 * sweep, 0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withValues(alpha: 0),
                            colors.lavender.withValues(alpha: 0.18),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Ring that expands out of the tab that was just selected.
class _Ripple extends StatelessWidget {
  const _Ripple({
    required this.center,
    required this.progress,
    required this.color,
  });

  final double center;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const curve = Cubic(0.2, 0.8, 0.3, 1);
    final t = curve.transform((progress / 1.1).clamp(0.0, 1.0));
    final scale = 0.6 + 1.7 * t;
    return Positioned(
      left: center - 23,
      top: 10,
      width: 46,
      height: 46,
      child: IgnorePointer(
        child: Opacity(
          opacity: (0.7 * (1 - t)).clamp(0.0, 1.0),
          child: Transform.scale(
            scale: scale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 1.5),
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
    required this.progress,
    required this.justArrived,
    required this.colors,
    required this.labelScaler,
    required this.onSelect,
  });

  final int index;
  final bool active;

  /// 1 when this tab owns the pill, 0 when it does not.
  final double progress;
  final bool justArrived;
  final AppColors colors;
  final TextScaler labelScaler;
  final ValueChanged<int> onSelect;

  /// scale 1 → .72 → 1.14 → 1, the design's `navPop`.
  static double _pop(double t) {
    if (t <= 0 || t >= 1) return 1;
    if (t < 0.30) return 1 - 0.28 * (t / 0.30);
    if (t < 0.65) return 0.72 + 0.42 * ((t - 0.30) / 0.35);
    return 1.14 - 0.14 * ((t - 0.65) / 0.35);
  }

  @override
  Widget build(BuildContext context) {
    final tab = GlassBottomNav.tabs[index];
    final reveal = Curves.easeOut.transform(progress.clamp(0.0, 1.0));
    final ink = Color.lerp(colors.textSecondary, colors.lavender, reveal)!;

    return Tappable(
      selected: active,
      label: tab.label,
      radius: 24,
      // Enabled when active too (a no-op) so it is not announced as disabled.
      onTap: active ? () {} : () => onSelect(index),
      child: ClipRect(
        // The box width and the label reveal run on different curves, so
        // mid-flight the content can be wider than the box. Clip it and let it
        // spill invisibly rather than reporting an overflow.
        child: OverflowBox(
          maxWidth: double.infinity,
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Transform.scale(
                scale: justArrived
                    ? _Tab._pop(((progress - 0.12) / 0.88).clamp(0.0, 1.0))
                    : 1,
                // Material Symbols carries outline vs filled on the `fill` axis,
                // so the glyph solidifies instead of swapping constants.
                child: Icon(
                  tab.icon,
                  size: 22 - 2 * reveal,
                  fill: reveal,
                  weight: 500,
                  opticalSize: 24,
                  color: ink,
                ),
              ),
              // The label grows out of the icon rather than appearing whole.
              ClipRect(
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: reveal,
                  child: Opacity(
                    opacity: reveal,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(
                        tab.label,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        softWrap: false,
                        textScaler: labelScaler,
                        style: AppTypography.labelMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.lavender,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
