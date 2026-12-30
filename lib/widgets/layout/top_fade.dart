import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Wraps a page that scrolls under the status bar ([child]) and fades it out
/// behind the clock and battery.
///
/// Nothing shows until the page has moved, so the sky at rest is untouched.
/// [bar] (of [barHeight]) stays put under the status bar, and the page then
/// fades out beneath it instead; it is given how far the page has scrolled.
class TopFade extends StatefulWidget {
  const TopFade(
    this.child, {
    super.key,
    this.bar,
    this.barHeight = 0,
    this.solid = false,
  });

  static const shadeKey = ValueKey('top-fade');

  final Widget child;
  final Widget Function(ValueListenable<double> scrolled)? bar;
  final double barHeight;

  /// Covers the page even before it has scrolled (selecting).
  final bool solid;

  @override
  State<TopFade> createState() => _TopFadeState();
}

class _TopFadeState extends State<TopFade> {
  /// The fade is in full after this much scrolling.
  static const double _ramp = 16;

  /// How far below the bar the page takes to come back.
  static const double _tail = 20;

  final _scrolled = ValueNotifier<double>(0);

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  /// Only the page's own scroll view, not a sideways row inside it. The
  /// metrics count too: a list that gets shorter moves back without a scroll,
  /// and a ScrollController says nothing about that.
  bool _follow(Notification n) {
    final metrics = switch (n) {
      ScrollNotification(depth: 0) => n.metrics,
      ScrollMetricsNotification(depth: 0) => n.metrics,
      _ => null,
    };
    if (metrics != null) _scrolled.value = metrics.pixels;
    return false;
  }

  Widget _shade(double solidHeight) {
    final page = context.colors.background;
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: widget.solid ? 1 : 0),
        duration: AppMotion.of(context, AppMotion.normal),
        curve: AppMotion.standard,
        builder: (context, cover, _) => ValueListenableBuilder(
          valueListenable: _scrolled,
          builder: (context, scrolled, _) {
            final a = math.max(cover, (scrolled / _ramp).clamp(0.0, 1.0));
            return DecoratedBox(
              key: TopFade.shadeKey,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    page.withValues(alpha: a),
                    page.withValues(alpha: a),
                    page.withValues(alpha: 0),
                  ],
                  stops: [0, solidHeight / (solidHeight + _tail), 1],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final solidHeight = MediaQuery.paddingOf(context).top + widget.barHeight;
    final bar = widget.bar;
    return Stack(
      fit: StackFit.expand,
      children: [
        // The bar is painted last but read first.
        Semantics(
          sortKey: const OrdinalSortKey(1),
          child: NotificationListener<Notification>(
              onNotification: _follow, child: widget.child),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: solidHeight + _tail,
          child: _shade(solidHeight),
        ),
        if (bar != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: solidHeight,
            child: Semantics(
              sortKey: const OrdinalSortKey(0),
              // Rows under the bar never take a tap meant for it.
              child: Listener(
                  behavior: HitTestBehavior.opaque, child: bar(_scrolled)),
            ),
          ),
      ],
    );
  }
}

/// First sliver of a scroll view with a [TopFade.bar] over it: takes no room,
/// but tells the viewport the top [height] is covered, so a row brought into
/// view by keyboard focus or a screen reader stops below the bar.
class TopFadeInset extends LeafRenderObjectWidget {
  const TopFadeInset({super.key, required this.height});

  final double height;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTopFadeInset(height);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderTopFadeInset).height = height;
}

class _RenderTopFadeInset extends RenderSliver {
  _RenderTopFadeInset(this._height);

  double _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  @override
  void performLayout() =>
      geometry = SliverGeometry(maxScrollObstructionExtent: _height);
}
