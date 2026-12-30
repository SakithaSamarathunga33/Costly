import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import '../theme/app_spacing.dart';

/// Soft entrance used when a screen or sheet first appears.
class ScreenEntrance extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Offset beginOffset;

  const ScreenEntrance({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 300),
    this.beginOffset = const Offset(0, 0.09),
  });

  @override
  State<ScreenEntrance> createState() => _ScreenEntranceState();
}

class _ScreenEntranceState extends State<ScreenEntrance>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.duration);
    _fade = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    _slide = Tween<Offset>(
      begin: widget.beginOffset,
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (noMotion(context)) {
      return widget.child;
    }
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _fade,
        child: SlideTransition(
          position: _slide,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Staggered fade + slide for a vertical list of blocks (dashboard sections, forms).
class StaggeredColumn extends StatelessWidget {
  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisAlignment mainAxisAlignment;
  final double beginSlideY;
  final int staggerMs;
  final int baseDurationMs;

  const StaggeredColumn({
    super.key,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.beginSlideY = 0.14,
    this.staggerMs = 30,
    this.baseDurationMs = 280,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return _StaggeredColumnBody(
      key: ValueKey(children.length),
      crossAxisAlignment: crossAxisAlignment,
      mainAxisAlignment: mainAxisAlignment,
      beginSlideY: beginSlideY,
      staggerMs: staggerMs,
      baseDurationMs: baseDurationMs,
      children: children,
    );
  }
}

class _StaggeredColumnBody extends StatefulWidget {
  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisAlignment mainAxisAlignment;
  final double beginSlideY;
  final int staggerMs;
  final int baseDurationMs;

  const _StaggeredColumnBody({
    super.key,
    required this.crossAxisAlignment,
    required this.mainAxisAlignment,
    required this.beginSlideY,
    required this.staggerMs,
    required this.baseDurationMs,
    required this.children,
  });

  @override
  State<_StaggeredColumnBody> createState() => _StaggeredColumnBodyState();
}

class _StaggeredColumnBodyState extends State<_StaggeredColumnBody>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late List<Animation<double>> _itemAnims;
  late List<Animation<Offset>> _slideAnims;

  /// Decided when first built: a page built while tickers are muted (Home,
  /// under the splash) arrives whole instead of popping in piece by piece.
  bool? _still;

  @override
  void initState() {
    super.initState();
    final n = widget.children.length;
    final totalMs =
        widget.baseDurationMs + (n > 0 ? (n - 1) * widget.staggerMs : 0);
    _c = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs.clamp(260, 700)),
    );

    _itemAnims = List.generate(n, (i) {
      final interval = _staggerInterval(i, n);
      return CurvedAnimation(
        parent: _c,
        curve: Interval(interval.$1, interval.$2, curve: Curves.easeOutCubic),
      );
    });

    _slideAnims = List.generate(n, (i) {
      return Tween<Offset>(
        begin: Offset(0, widget.beginSlideY),
        end: Offset.zero,
      ).animate(_itemAnims[i]);
    });

    _c.forward();
  }

  /// (start, end) in 0..1 for stagger item [index] of [count].
  static (double, double) _staggerInterval(int index, int count) {
    if (count <= 1) return (0.0, 1.0);
    final step = 0.65 / (count + 0.5);
    final start = (index * step).clamp(0.0, 0.85);
    final end = (start + 0.42).clamp(start + 0.08, 1.0);
    return (start, end);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_still ??= noMotion(context)) {
      return Column(
        crossAxisAlignment: widget.crossAxisAlignment,
        mainAxisAlignment: widget.mainAxisAlignment,
        children: widget.children,
      );
    }
    final n = widget.children.length;
    return Column(
      crossAxisAlignment: widget.crossAxisAlignment,
      mainAxisAlignment: widget.mainAxisAlignment,
      children: [
        for (int i = 0; i < n; i++)
          RepaintBoundary(
            child: FadeTransition(
              opacity: _itemAnims[i],
              child: SlideTransition(
                position: _slideAnims[i],
                child: widget.children[i],
              ),
            ),
          ),
      ],
    );
  }
}

/// Light press feedback for tappable rows and chips.
class AnimatedTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  const AnimatedTap({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
  });

  @override
  State<AnimatedTap> createState() => _AnimatedTapState();
}

class _AnimatedTapState extends State<AnimatedTap>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 90),
      reverseDuration: const Duration(milliseconds: 140),
    );
    _scale = Tween<double>(begin: 1.0, end: widget.pressedScale).animate(
      CurvedAnimation(
        parent: _c,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animating = !noMotion(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        if (animating) _c.forward();
      },
      onTapUp: (_) {
        if (animating) _c.reverse();
        widget.onTap?.call();
      },
      onTapCancel: () {
        if (animating) _c.reverse();
      },
      child: animating
          ? ScaleTransition(
              scale: _scale,
              child: widget.child,
            )
          : widget.child,
    );
  }
}

/// True when the OS asked for reduced motion, or the subtree's tickers are muted.
bool noMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ||
    !TickerMode.valuesOf(context).enabled;

/// One item of a staggered reveal: waits [delay], then fades + slides up.
/// Cheap enough to sprinkle over list children (see [staggered]).
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final double beginSlideY;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 260),
    this.beginSlideY = 0.12,
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  bool? _still;
  AnimationController? _c;
  Animation<double>? _fade;
  Animation<Offset>? _slide;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null || (_still ??= noMotion(context))) return;
    // Delay folded in as an Interval so there is no timer to cancel on dispose.
    final total = widget.delay + widget.duration;
    _c = AnimationController(vsync: this, duration: total)..forward();
    final curve = CurvedAnimation(
      parent: _c!,
      curve: Interval(
        widget.delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: Curves.easeOutCubic,
      ),
    );
    _fade = curve;
    _slide = Tween<Offset>(
      begin: Offset(0, widget.beginSlideY),
      end: Offset.zero,
    ).animate(curve);
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_fade == null) return widget.child;
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _fade!,
        child: SlideTransition(position: _slide!, child: widget.child),
      ),
    );
  }
}

/// Staggers an existing child list — for `ListView(children: staggered([...]))`.
///
/// Only the first [maxStaggered] children animate. The rest are returned as
/// they are: they start below the fold, and wrapping them would spin up an
/// AnimationController per row (Profile alone has about twenty) for motion
/// nobody sees.
List<Widget> staggered(
  List<Widget> children, {
  int staggerMs = 28,
  int maxStaggered = 6,
  double beginSlideY = 0.12,
}) {
  return [
    for (int i = 0; i < children.length; i++)
      if (i < maxStaggered)
        FadeSlideIn(
          delay: Duration(milliseconds: i * staggerMs),
          beginSlideY: beginSlideY,
          child: children[i],
        )
      else
        children[i],
  ];
}

/// Presses [child] in to [scale] while a finger is down and lets it back out
/// on release, or as soon as the finger moves off (a scroll). Raw pointer
/// events, so it never joins the gesture arena or delays the tap it sits on.
/// Still under reduced motion and while not [enabled].
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.scale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final double scale;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  Offset? _downAt;

  void _set(Offset? at) {
    // A pointer-up can arrive after the pressed widget has gone.
    if (!mounted) return;
    if ((_downAt == null) != (at == null)) setState(() => _downAt = at);
  }

  @override
  Widget build(BuildContext context) {
    final pressed = _downAt != null && widget.enabled && !noMotion(context);
    return Listener(
      onPointerDown: (e) => _set(e.position),
      onPointerMove: (e) {
        final at = _downAt;
        if (at != null && (e.position - at).distance > kTouchSlop) _set(null);
      },
      onPointerUp: (_) => _set(null),
      onPointerCancel: (_) => _set(null),
      child: AnimatedScale(
        scale: pressed ? widget.scale : 1,
        duration: AppMotion.fast,
        curve: AppMotion.standard,
        child: widget.child,
      ),
    );
  }
}

/// Where [key]'s box paints on screen, any scale above it (a FittedBox)
/// included; null when it is not laid out.
Rect? paintedRect(GlobalKey key) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return MatrixUtils.transformRect(
      box.getTransformTo(null), Offset.zero & box.size);
}

/// Flies [child] in from [from], a screen rect taken before a layout change,
/// to where it now lays out, scaling with it: one element carried across two
/// states of a screen (Family's amount moving from the keypad page into the
/// confirm row). [anchor] marks the part of [child] that lines up with
/// [from]; the whole child when null. Still without [from] or under reduced
/// motion.
class CarryFrom extends StatefulWidget {
  const CarryFrom({
    super.key,
    required this.from,
    required this.child,
    this.anchor,
    this.duration = AppMotion.normal,
  });

  final Rect? from;
  final Widget child;
  final GlobalKey? anchor;
  final Duration duration;

  @override
  State<CarryFrom> createState() => _CarryFromState();
}

class _CarryFromState extends State<CarryFrom>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration);
  final _self = GlobalKey();

  /// Hidden for the one frame it takes to measure where it landed.
  bool _measuring = false;
  double _scale = 1;
  Offset _pivot = Offset.zero;
  Offset _shift = Offset.zero;

  bool? _still;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decided once: under reduced motion it never hides or measures.
    if (_still != null) return;
    _still = widget.from == null || noMotion(context);
    if (_still!) return;
    _measuring = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _start() {
    if (!mounted) return;
    final from = widget.from!;
    final me = paintedRect(_self);
    final to = paintedRect(widget.anchor ?? _self);
    if (me != null && to != null && to.height > 0) {
      _scale = from.height / to.height;
      _pivot = to.topLeft - me.topLeft;
      _shift = from.topLeft - to.topLeft;
      _c.forward();
    }
    setState(() => _measuring = false);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: _self,
      child: Opacity(
        opacity: _measuring ? 0 : 1,
        child: AnimatedBuilder(
          animation: _c,
          // The flight moves a picture; the content under it is not repainted.
          child: RepaintBoundary(child: widget.child),
          builder: (context, child) {
            final t =
                _c.isAnimating ? AppMotion.standard.transform(_c.value) : 1.0;
            final k = _scale + (1 - _scale) * t;
            final at = _pivot + _shift * (1 - t);
            return Transform(
              transform: Matrix4.identity()
                ..translateByDouble(at.dx, at.dy, 0, 1)
                ..scaleByDouble(k, k, 1, 1)
                ..translateByDouble(-_pivot.dx, -_pivot.dy, 0, 1),
              child: child,
            );
          },
        ),
      ),
    );
  }
}
