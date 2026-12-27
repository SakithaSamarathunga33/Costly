import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Home's sky: a moon that turns slowly and is lit by [lit] (the share of the
/// month's budget left), between two layers of drifting cloud, on a still sky
/// per theme that ends in the page background.
///
/// The turn is `shaders/moon.frag` wrapping a flat map of the surface on a
/// sphere; the shadow is separate, so turning never changes the phase. It
/// draws only while it can be seen: not when [active] is false (scrolled
/// away), on a hidden tab, under another route, or with animations off.
class MoonSky extends StatefulWidget {
  const MoonSky({super.key, required this.lit, this.active = true});

  final double lit;
  final bool active;

  /// Height of the sky for a screen [width] wide.
  static double heightFor(double width) => width * 1.45;

  /// Where the moon sits, in the sky's own coordinates.
  static Rect moonRect(double width, double topInset) => Rect.fromCircle(
      center: Offset(width * 0.82, topInset + 72 + width * 0.26),
      radius: width * 0.26);

  /// Where the surface and the front clouds stand when Home opens. The
  /// splash hands over its moon at exactly these.
  static const double openingTurn = 0.26;
  static const double openingCloudShift = 0.3;

  /// Loads the shader and its pictures once; `main` starts it during the
  /// splash. A test that wants to see the moon awaits it in real time.
  static Future<void> preload() => _Art.load();

  /// Null until [preload] is done. The caller disposes it.
  static ui.FragmentShader? shader() => _Art.ready?.program.fragmentShader();

  /// The lit rim's own glow, on the left; it goes with the light.
  static void paintGlow(
      Canvas canvas, Rect moon, double lit, AppColors colors) {
    final glow =
        moon.shift(Offset(-moon.width * 0.05, 0)).inflate(moon.width * 0.096);
    canvas.drawCircle(
      glow.center,
      glow.width / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            for (final a in [0.0, 0.62, 0.2, 0.0])
              (colors.isDark ? const Color(0xFFCDB8FF) : Colors.white)
                  .withValues(alpha: a * math.min(1, lit * 3)),
          ],
          stops: const [0.70, 0.80, 0.88, 1],
        ).createShader(glow),
    );
  }

  static void paintMoon(Canvas canvas, Rect moon, ui.FragmentShader shader,
      double lit, double turn, AppColors colors,
      {bool onPage = false}) {
    final dark = colors.isDark;
    // On the white page the morning sky's blue looks foreign: violet there.
    final high = dark ? const Color(0xFFFBF8FF) : const Color(0xFFFFFFFF);
    final low = dark
        ? const Color(0xFF56448A)
        : Color(onPage ? 0xFFBFB2E2 : 0xFFB4BAE6);
    final night = dark
        ? const Color(0xFF241845)
        : Color(onPage ? 0xFF8A7FB8 : 0xFF8290D3);
    // In the shader's order.
    final uniforms = [
      ...[moon.left, moon.top, moon.width, turn, lit],
      ...[high.r, high.g, high.b],
      ...[low.r, low.g, low.b],
      ...[night.r, night.g, night.b, dark ? 0.96 : 0.85],
    ];
    for (final (i, v) in uniforms.indexed) {
      shader.setFloat(i, v);
    }
    shader.setImageSampler(0, _Art.ready!.map,
        filterQuality: FilterQuality.low);
    canvas.drawRect(moon, Paint()..shader = shader);
  }

  /// Few and faint, on the open sky: x and y (of the width), radius.
  static const _stars = [
    (0.07, 0.30, 0.9),
    (0.19, 0.22, 0.6),
    (0.31, 0.35, 0.8),
    (0.46, 0.24, 0.6),
    (0.53, 0.44, 0.9),
    (0.40, 0.55, 0.6),
    (0.14, 0.60, 0.7),
    (0.60, 0.15, 0.7),
    (0.88, 0.18, 0.6),
  ];

  /// Home's stars, twinkling as [t] runs from 0 to 1; dark only.
  static void paintStars(
      Canvas canvas, double width, double topInset, double t, AppColors colors,
      {double opacity = 1}) {
    if (!colors.isDark || opacity <= 0) return;
    for (final (i, (x, y, r)) in _stars.indexed) {
      final glow = 0.5 + 0.5 * math.sin((t * 40 + i * 0.37) * 2 * math.pi);
      canvas.drawCircle(
          Offset(x * width, topInset + y * width),
          r,
          Paint()
            ..color =
                Color.fromRGBO(237, 232, 250, (0.2 + 0.4 * glow) * opacity));
    }
  }

  /// The wide soft light around the moon: as bright as the moon is full.
  static void paintHalo(Canvas canvas, Rect moon, double lit, AppColors colors,
      {double opacity = 1}) {
    final dark = colors.isDark;
    final halo = moon.inflate(moon.width * 0.34);
    canvas.drawCircle(
      halo.center,
      halo.width / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            for (final a in [0.55, 0.5, 0.14, 0.0])
              (dark ? const Color(0xFF9C84E6) : Colors.white).withValues(
                  alpha: a * (dark ? 0.15 + 0.6 * lit : 0.8) * opacity),
          ],
          stops: const [0, 0.58, 0.76, 1],
        ).createShader(halo),
    );
  }

  /// One strip of cloud from edge to edge, [width] wide per repeat and
  /// centred on [centre]; [shift] 0-1 is one whole pass. The [front] clouds
  /// cross the moon, the far ones sit behind it. Nothing until [preload].
  static void paintClouds(Canvas canvas, Size size, AppColors colors,
      {required bool front,
      required double shift,
      required double width,
      required double centre,
      required double lit,
      double opacity = 1}) {
    final art = _Art.ready;
    if (art == null || opacity <= 0) return;
    final dark = colors.isDark;
    final image = front ? art.front : art.back;
    final color = front
        ? (dark ? const Color(0xFF7F68B8) : Colors.white)
            .withValues(alpha: (dark ? 0.6 + 0.25 * lit : 0.95) * opacity)
        : (dark ? const Color(0xFFB7A6E6) : Colors.white)
            .withValues(alpha: (dark ? 0.35 : 0.8) * opacity);
    final height = width * image.height / image.width;
    final paint = Paint()
      ..filterQuality = FilterQuality.low
      ..colorFilter = ColorFilter.mode(color, BlendMode.srcIn);
    final src =
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    for (var x = (shift % 1) * width - width; x < size.width; x += width) {
      canvas.drawImageRect(image, src,
          Rect.fromLTWH(x, centre - height / 2, width, height), paint);
    }
  }

  @override
  State<MoonSky> createState() => _MoonSkyState();
}

class _Art {
  _Art(this.program, this.map, this.front, this.back);

  final ui.FragmentProgram program;
  final ui.Image map, front, back;

  static _Art? ready;
  static Future<void>? _loading;

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      const dir = 'assets/images/home/moon_';
      final program = await ui.FragmentProgram.fromAsset('shaders/moon.frag');
      final images = await Future.wait([
        for (final n in ['map', 'clouds_front', 'clouds_back'])
          _image('$dir$n.webp'),
      ]);
      ready = _Art(program, images[0], images[1], images[2]);
    } catch (e, st) {
      // The sky and every figure still show; only the moon is missing.
      debugPrint('Moon artwork: $e\n$st');
      _loading = null; // the next Home tries again
    }
  }

  static Future<ui.Image> _image(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }
}

class _MoonSkyState extends State<MoonSky> with TickerProviderStateMixin {
  /// 0-1 over a loop that holds whole turns of the moon and whole passes of
  /// each cloud strip, so it repeats without a jump. Stepped by a timer, not a
  /// ticker: it moves a few pixels a second, and a ticker would make the whole
  /// page draw 60 times a second for as long as Home is open.
  final _drift = ValueNotifier<double>(0);
  static const _loop = Duration(minutes: 4);
  static const _step = Duration(milliseconds: 40);
  Timer? _drifting;

  /// A timer, unlike a ticker, would run on in the background.
  late final AppLifecycleListener _life;

  /// Moves the shadow from [_from] to [_to].
  late final _phase = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600));
  double _from = 1;

  /// The extra quarter-ish turn on opening, once; apart from [_phase], so a
  /// new phase never jerks the surface.
  late final _entry = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400));
  late double _to = widget.lit;
  ui.FragmentShader? _shader;
  bool _still = false;
  final bool _readyAtOnce = _Art.ready != null;

  double get _lit =>
      ui.lerpDouble(_from, _to, Curves.easeInOutCubic.transform(_phase.value))!;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onHide: _stopDrift, onShow: _run);
    if (_Art.ready != null) {
      _shader = _Art.ready!.program.fragmentShader();
      return;
    }
    _Art.load().then((_) {
      if (!mounted || _Art.ready == null) return;
      setState(() => _shader = _Art.ready!.program.fragmentShader());
      _run();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _run();
  }

  @override
  void didUpdateWidget(MoonSky old) {
    super.didUpdateWidget(old);
    if (old.lit != widget.lit) {
      _from = _lit;
      _to = widget.lit;
      _phase.value = 0;
    }
    _run();
  }

  void _run() {
    if (_shader == null) return;
    if (_still) {
      _phase.value = 1;
      _entry.value = 1;
      _stopDrift();
      return;
    }
    final seen = widget.active &&
        // Muted on a hidden tab, and while the splash hands over to Home.
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    // The phase waits for the sheet above to close, so the change is seen.
    if (seen && _phase.value < 1 && !_phase.isAnimating) _phase.forward();
    if (seen && _entry.isDismissed) _entry.forward();
    if (!seen) return _stopDrift();
    _drifting ??= Timer.periodic(
        _step,
        (_) => _drift.value =
            (_drift.value + _step.inMilliseconds / _loop.inMilliseconds) % 1);
  }

  void _stopDrift() {
    _drifting?.cancel();
    _drifting = null;
  }

  @override
  void dispose() {
    _life.dispose();
    _stopDrift();
    _drift.dispose();
    _phase.dispose();
    _entry.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final width = MediaQuery.sizeOf(context).width;
    final cache = (width * MediaQuery.devicePixelRatioOf(context)).round();
    final theme = colors.isDark ? 'dark' : 'light';
    final shader = _shader;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: SizedBox(
          height: MoonSky.heightFor(width),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: colors.background),
              Image.asset(
                'assets/images/home/moon_sky_$theme.webp',
                fit: BoxFit.fill,
                cacheWidth: cache > 0 ? cache : null,
                gaplessPlayback: true,
              ),
              if (shader != null)
                RepaintBoundary(
                  child: TweenAnimationBuilder<double>(
                    // Fades in only when it came late.
                    tween: Tween(begin: _readyAtOnce ? 1 : 0, end: 1),
                    duration: AppMotion.of(context, AppMotion.normal),
                    builder: (_, opacity, child) =>
                        Opacity(opacity: opacity, child: child),
                    child: CustomPaint(
                      painter: _SkyPainter(
                        state: this,
                        shader: shader,
                        colors: colors,
                        topInset: MediaQuery.paddingOf(context).top,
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

class _SkyPainter extends CustomPainter {
  _SkyPainter({
    required this.state,
    required this.shader,
    required this.colors,
    required this.topInset,
  }) : super(
            repaint:
                Listenable.merge([state._drift, state._phase, state._entry]));

  final _MoonSkyState state;
  final ui.FragmentShader shader;
  final AppColors colors;
  final double topInset;

  @override
  void paint(Canvas canvas, Size size) {
    final t = state._drift.value;
    final lit = state._lit;
    final w = size.width;
    final moon = MoonSky.moonRect(w, topInset);
    canvas.clipRect(Offset.zero & size);

    MoonSky.paintStars(canvas, w, topInset, t, colors);
    MoonSky.paintHalo(canvas, moon, lit, colors);
    MoonSky.paintGlow(canvas, moon, lit, colors);

    MoonSky.paintClouds(canvas, size, colors,
        front: false,
        shift: t,
        width: w * 2,
        centre: moon.center.dy + w * 0.06,
        lit: lit);

    // Three turns a loop, starting with the seas in view.
    final turn = 0.12 -
        3 * t +
        (MoonSky.openingTurn - 0.12) *
            (1 - Curves.easeOutCubic.transform(state._entry.value));
    MoonSky.paintMoon(canvas, moon, shader, lit, turn, colors);

    MoonSky.paintClouds(canvas, size, colors,
        front: true,
        shift: 2 * t + MoonSky.openingCloudShift,
        width: w * 1.5,
        centre: moon.bottom - w * 0.05,
        lit: lit);

    // Keeps the left, where the figures sit, calm; and ends in the page. Each
    // only where it shows: they are drawn with every step of the clouds.
    final clear = colors.background.withValues(alpha: 0);
    canvas.drawRect(
        Rect.fromLTWH(0, 0, w * 0.62, size.height),
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(w * 0.62, 0),
              [colors.background.withValues(alpha: 0.6), clear]));
    canvas.drawRect(
        Rect.fromLTRB(0, moon.bottom + w * 0.05, w, size.height),
        Paint()
          ..shader = ui.Gradient.linear(Offset(0, moon.bottom + w * 0.05),
              Offset(0, moon.bottom + w * 0.4), [clear, colors.background]));
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.colors != colors || old.topInset != topInset || old.shader != shader;
}
