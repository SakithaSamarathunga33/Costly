import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/profile_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/brand_mark.dart';
import '../widgets/feedback/load_error_state.dart';
import 'main_shell.dart';
import 'setup_screen.dart';

/// The launch screen from the design's `Costly Splash`.
///
/// An 1800ms sequence builds the brand — ambient glows, the logo resolving out
/// of a blur, the orbit, the wordmark, a light sweep across the mark, the
/// tagline, the sparkline drawing itself, then the progress line and status
/// line. After that the orbit, drifting glows and travelling progress dot carry
/// the wait until initialization finishes; the exit is triggered by that
/// finishing, never by a timer.
///
/// The splash is always dark, whatever theme the app is set to.
class CostlySplashScreen extends StatefulWidget {
  const CostlySplashScreen({super.key});

  /// Where the splash hands off: the tab shell, never a bare tab screen,
  /// which would arrive without the nav bar.
  @visibleForTesting
  static Widget handoffTarget({required bool isSetUp}) =>
      isSetUp ? const MainShell() : const SetupScreen();

  @override
  State<CostlySplashScreen> createState() => _CostlySplashScreenState();
}

class _CostlySplashScreenState extends State<CostlySplashScreen>
    with TickerProviderStateMixin {
  // ── The design's easing set ───────────────────────────────────────────────
  static const _out = Cubic(0.33, 1, 0.68, 1);
  static const _quart = Cubic(0.25, 1, 0.5, 1);
  static const _io = Cubic(0.65, 0, 0.35, 1);

  /// The design frame every hard-coded offset below is authored against.
  static const Size _frame = Size(390, 844);

  static const _messages = [
    'Preparing your dashboard',
    'Securing your data',
    'Loading your finances',
    'Almost ready',
  ];

  /// The whole build-up. Every element is an [Interval] of this one, in
  /// milliseconds, so it must outlast the latest phase (the sparkline dot
  /// settles at 2700).
  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2700));

  /// Orbit rotation; the glow drifts and particles ride it at their own rates.
  late final AnimationController _ambient = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 5200));

  /// Progress dot travelling the line and back.
  late final AnimationController _dot = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600));

  late final AnimationController _exit = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 950));

  int _msg = 0;
  Timer? _msgTimer;
  bool _reduced = false;

  /// The saved profile could not be read. The splash stops here with a Retry
  /// instead of handing off: setup would overwrite the real profile.
  bool _failed = false;

  /// Nothing can be shorter than the build-up plus a beat on the first status
  /// line, or the sequence reads as a flicker on a fast connection.
  static const _minVisible = Duration(milliseconds: 2900);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
  }

  Future<void> _start() async {
    if (!mounted) return;
    if (_reduced) {
      _intro.value = 1;
    } else {
      _intro.forward();
      _ambient.repeat();
      _dot.repeat(reverse: true);
      // Status line cycles while the wait lasts, stopping on the last message.
      _msgTimer = Timer.periodic(const Duration(milliseconds: 900), (t) {
        if (!mounted || _msg >= _messages.length - 1) return t.cancel();
        setState(() => _msg++);
      });
    }

    await _loadAndEnter(
        _reduced ? const Duration(milliseconds: 300) : _minVisible);
  }

  /// Loads what Home needs, then hands off. A profile that cannot be read
  /// stops on [LoadErrorState]; Retry runs this again.
  Future<void> _loadAndEnter(Duration minVisible) async {
    final auth = Provider.of<ProfileProvider>(context, listen: false);
    final tx = Provider.of<TransactionProvider>(context, listen: false);
    final wallets = Provider.of<WalletProvider>(context, listen: false);
    Future<void> load() async {
      await auth.initialize();
      if (auth.isSetUp) {
        // Independent reads, so they run together. The splash owns the one
        // cold-start transactions fetch; Home skips it once this has loaded.
        await Future.wait([
          tx.fetchTransactions(auth.userId),
          wallets.fetch(auth.userId),
        ]);
      }
    }

    await Future.wait([load(), Future<void>.delayed(minVisible)]);
    if (!mounted) return;

    if (auth.loadFailed) {
      _msgTimer?.cancel();
      setState(() => _failed = true);
      return;
    }
    _msgTimer?.cancel();
    setState(() => _msg = _messages.length - 1);

    // The hand-off starts with the logo and glow; the incoming screen rises
    // under the tail of it.
    await _exit.animateTo(_reduced ? 1 : 0.32,
        duration: _reduced ? Duration.zero : null);
    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      _handoffRoute(CostlySplashScreen.handoffTarget(isSetUp: auth.isSetUp)),
      (_) => false,
    );
  }

  void _retry() {
    setState(() => _failed = false);
    unawaited(_loadAndEnter(Duration.zero));
  }

  /// The incoming screen fades up from .97 over 700ms, which is the second half
  /// of the design's exit.
  PageRouteBuilder<void> _handoffRoute(Widget page) => PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => page,
        transitionDuration: const Duration(milliseconds: 700),
        transitionsBuilder: (context, animation, _, child) {
          if (MediaQuery.disableAnimationsOf(context)) {
            return FadeTransition(opacity: animation, child: child);
          }
          final curved = CurvedAnimation(parent: animation, curve: _io);
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
              child: child,
            ),
          );
        },
      );

  @override
  void dispose() {
    _msgTimer?.cancel();
    _intro.dispose();
    _ambient.dispose();
    _dot.dispose();
    _exit.dispose();
    super.dispose();
  }

  /// Progress of one phase of the build-up, in milliseconds against [_intro].
  double _phase(int startMs, int durationMs, Curve curve) {
    if (_reduced) {
      return Curves.easeOut.transform((_intro.value * 12).clamp(0.0, 1.0));
    }
    final ms = _intro.value * _intro.duration!.inMilliseconds;
    final t = ((ms - startMs) / durationMs).clamp(0.0, 1.0);
    return curve.transform(t);
  }

  @override
  Widget build(BuildContext context) {
    // Follows the app's theme: Midnight in dark, Warm Minimal in light.
    final colors = context.colors;

    return Scaffold(
      backgroundColor: colors.background,
      // Only this wrapper follows the exit; each element below listens to
      // the controllers it needs, so a frame no longer rebuilds the lot.
      body: AnimatedBuilder(
        animation: _exit,
        child: _body(colors),
        builder: (context, child) {
          final exit = _exit.value;
          return Opacity(
            // The splash itself only starts leaving once the glow has flooded.
            opacity: (1 - ((exit - 0.32) / 0.68).clamp(0.0, 1.0)),
            child: Transform.scale(
              scale: 1 + 0.06 * ((exit - 0.32) / 0.68).clamp(0.0, 1.0),
              child: child,
            ),
          );
        },
      ),
    );
  }

  Widget _body(AppColors colors) {
    final size = MediaQuery.sizeOf(context);
    final sx = size.width / _frame.width;
    final sy = size.height / _frame.height;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Glows, orbit, particles and the sparkline are one painter.
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_intro, _ambient, _exit]),
            builder: (context, _) => CustomPaint(
              painter: _SplashPainter(
                colors: colors,
                glowMain: _phase(150, 700, _quart),
                glow2: _phase(200, 1000, _out),
                glow3: _phase(500, 1200, _out),
                orbit: _phase(850, 700, _out),
                particles: _phase(600, 1400, _out),
                spark: _failed ? 0 : _phase(1300, 1000, _io),
                sparkFade: _failed ? 0 : _phase(1300, 400, _out),
                sparkDot: _failed ? 0 : _phase(2250, 450, _out),
                ambient: _ambient.value,
                exit: _exit.value,
                reduced: _reduced,
                scaleX: sx,
                scaleY: sy,
              ),
            ),
          ),
        ),
        // A builder between Stack and Positioned is fine: the parent data
        // still lands on the Stack's direct render child.
        AnimatedBuilder(
          animation: Listenable.merge([_intro, _exit]),
          builder: (context, _) => _logoBlock(colors, sy),
        ),
        if (_failed)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              child: LoadErrorState(
                title: "Couldn't open your data",
                message: 'Nothing was changed. Try again, or restart Costly.',
                onRetry: _retry,
              ),
            ),
          )
        else
          AnimatedBuilder(
            animation: Listenable.merge([_intro, _dot]),
            builder: (context, _) => _bottomBlock(colors, sy),
          ),
      ],
    );
  }

  Widget _logoBlock(AppColors colors, double sy) {
    final logo = _phase(350, 600, _out);
    final word = _phase(900, 500, _out);
    final tag = _phase(1200, 450, _out);
    final sweep = _phase(1100, 650, _io);
    // The logo pushes to 1.08 as the exit begins.
    final exitScale =
        1 + 0.08 * _io.transform((_exit.value / 0.37).clamp(0.0, 1.0));

    return Positioned(
      left: 0,
      right: 0,
      top: 244 * sy,
      child: Column(
        children: [
          SizedBox(
            width: 220,
            height: 220,
            child: Center(
              child: Transform.scale(
                scale: (_reduced ? 1 : 0.75 + 0.25 * logo) * exitScale,
                child: Opacity(
                  opacity: logo,
                  child: ImageFiltered(
                    // Resolves out of a blur rather than simply fading in.
                    imageFilter: ui.ImageFilter.blur(
                      sigmaX: 14 * (1 - logo),
                      sigmaY: 14 * (1 - logo),
                      tileMode: TileMode.decal,
                    ),
                    child: _LogoTile(colors: colors, sweep: sweep),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Opacity(
            opacity: word,
            child: Transform.translate(
              offset: Offset(0, 12 * (1 - word)),
              child: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text(
                  'COSTLY',
                  style: TextStyle(
                    fontFamily: AppTypography.headingFamily,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 6,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Opacity(
            opacity: 0.6 * tag,
            child: Transform.translate(
              offset: Offset(0, 8 * (1 - tag)),
              child: Text(
                'Your money. Your control.',
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBlock(AppColors colors, double sy) {
    final prog = _phase(1500, 500, _out);
    final status = _phase(1800, 400, _out);
    // 0 → 1 → 0 across the line, held centred under reduced motion.
    final dot = _reduced ? 0.5 : _dot.value;

    return Positioned(
      left: 0,
      right: 0,
      bottom: 92 * sy,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The sparkline is painted; this reserves its slot.
          const SizedBox(height: 44, width: 140),
          SizedBox(
            height: 16,
            child: Opacity(
              opacity: status,
              child: Transform.translate(
                offset: Offset(0, 4 * (1 - status)),
                child: AnimatedSwitcher(
                  duration: _reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 260),
                  child: Text(
                    _messages[_msg],
                    key: ValueKey(_msg),
                    style: AppTypography.bodySmall.copyWith(
                      fontSize: 12,
                      letterSpacing: 0.3,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Opacity(
            opacity: prog,
            child: Transform.scale(
              scaleX: _reduced ? 1 : prog,
              child: SizedBox(
                width: 120,
                height: 6,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 2,
                      height: 2,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(1),
                          gradient: LinearGradient(colors: [
                            colors.primary.withValues(alpha: 0.3),
                            colors.primary,
                            colors.primary.withValues(alpha: 0.3),
                          ]),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 120 * _io.transform(dot) - 3,
                      top: 0,
                      width: 6,
                      height: 6,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.gold,
                          boxShadow: [
                            BoxShadow(color: colors.gold, blurRadius: 8),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The 92px app icon with the light sweep across it.
class _LogoTile extends StatelessWidget {
  const _LogoTile({required this.colors, required this.sweep});

  final AppColors colors;

  /// 0 → 1 travel of the sweep bar.
  final double sweep;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 92,
      height: 92,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          const BrandMark(size: 92, glow: true),
          if (sweep > 0 && sweep < 1)
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(92 * 0.22),
                child: Stack(children: [
                  Positioned(
                    top: -20,
                    bottom: -20,
                    left: -60 + 180 * sweep,
                    width: 46,
                    child: Opacity(
                      // Fades in over the first fifth and out over the last quarter.
                      opacity: sweep < 0.2
                          ? sweep / 0.2
                          : (sweep > 0.75 ? (1 - sweep) / 0.25 : 1),
                      child: Transform(
                        transform: Matrix4.skewX(-0.3142), // -18°
                        alignment: Alignment.center,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                colors.primary.withValues(alpha: 0),
                                colors.primary.withValues(alpha: 0.5),
                                colors.lavender.withValues(alpha: 0.55),
                                colors.gold.withValues(alpha: 0.5),
                                colors.primary.withValues(alpha: 0.4),
                                colors.primary.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

/// One deterministic drifting mote.
class _Particle {
  const _Particle(this.x, this.y, this.size, this.color, this.opacity,
      this.blur, this.dx, this.dy, this.periodMs, this.phase);

  final double x;
  final double y;
  final double size;
  final Color color;
  final double opacity;
  final double blur;
  final double dx;
  final double dy;
  final double periodMs;
  final double phase;
}

/// Glows, orbit, particles and the sparkline in one pass.
class _SplashPainter extends CustomPainter {
  _SplashPainter({
    required this.colors,
    required this.glowMain,
    required this.glow2,
    required this.glow3,
    required this.orbit,
    required this.particles,
    required this.spark,
    required this.sparkFade,
    required this.sparkDot,
    required this.ambient,
    required this.exit,
    required this.reduced,
    required this.scaleX,
    required this.scaleY,
  });

  final AppColors colors;
  final double glowMain;
  final double glow2;
  final double glow3;
  final double orbit;
  final double particles;
  final double spark;
  final double sparkFade;
  final double sparkDot;

  /// 0 → 1 → 0 loop driving the orbit and the ambient drift.
  final double ambient;
  final double exit;
  final bool reduced;
  final double scaleX;
  final double scaleY;

  static const _amber500 = Color(0xFFF59E0B);

  /// The design's twelve motes, from its own seeded generator so the layout is
  /// identical rather than merely similar.
  static final List<_Particle> _motes = _buildMotes();

  static List<_Particle> _buildMotes() {
    var seed = 7;
    double rnd() {
      seed = (seed * 9301 + 49297) % 233280;
      return seed / 233280;
    }

    const cols = [
      Color(0xFF6C43A8), // primary
      Color(0xFF9B6BD6), // brand gradient end
      _amber500,
    ];
    return List.generate(12, (i) {
      final ang = rnd() * math.pi * 2;
      final rad = 90 + rnd() * 110;
      final x = 195 + math.cos(ang) * rad * 0.95;
      final y = 354 + math.sin(ang) * rad * 1.25;
      final s = 2 + rnd() * 3;
      final o = 0.18 + rnd() * 0.3;
      final blur = rnd() * 1.4;
      final dx = ((rnd() - 0.5) * 36).roundToDouble();
      final dyBase = (-8 - rnd() * 22).roundToDouble();
      final dy = rnd() > 0.7 ? -dyBase : dyBase;
      final period = (5000 + rnd() * 4000).roundToDouble();
      return _Particle(
          x, y, s, cols[i % 3], o, blur, dx, dy, period, i * 180 / period);
    });
  }

  /// Radial bloom, authored as `radial-gradient(circle, <tint>, transparent X%)`.
  void _glow(Canvas canvas, Offset center, double radius, Color tint,
      double stop, double opacity) {
    if (opacity <= 0) return;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          radius,
          [tint.withValues(alpha: tint.a * opacity), tint.withValues(alpha: 0)],
          [0, stop],
        ),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    double dx(double v) => v * scaleX;
    double dy(double v) => v * scaleY;

    // Page wash: primary at 9% over the background, gone by 70%.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(w / 2, h * 0.42),
          w * 0.9,
          [
            Color.lerp(colors.background, colors.primary, 0.09)!,
            colors.background,
          ],
          [0, 0.7],
        ),
    );

    // Ambient drift: one loop, each glow riding it at its own amplitude.
    final drift = reduced ? 0.0 : math.sin(ambient * math.pi * 2);
    final exitScale =
        1 + 4 * _CostlySplashScreenCurves.io((exit / 0.9).clamp(0.0, 1.0));

    _glow(
      canvas,
      Offset(dx(-60 + 160) + drift * 20, dy(170 + 160) - drift * 15),
      dx(160),
      // A deep-purple bloom reads as a smudge on paper, so light mode uses a
      // faint brand tint instead.
      colors.isDark
          ? Color.lerp(colors.primary, Colors.black, 0.35)!
              .withValues(alpha: 0.55)
          : colors.primary.withValues(alpha: 0.14),
      0.68,
      glow2,
    );
    _glow(
      canvas,
      Offset(w - dx(-40 + 110) - drift * 15, dy(360 + 110) + drift * 12),
      dx(110),
      _amber500.withValues(alpha: 0.12),
      0.68,
      glow3,
    );
    _glow(
      canvas,
      Offset(w / 2 + drift * 4, dy(354) - drift * 5),
      dx(190) * (reduced ? 1 : (0.85 + 0.15 * glowMain)) * exitScale,
      colors.primary.withValues(alpha: colors.isDark ? 0.34 : 0.22),
      0.64,
      glowMain,
    );

    _paintParticles(canvas, dx, dy);
    _paintOrbit(canvas, Offset(w / 2, dy(244) + 110));
    _paintSparkline(canvas, w, h, dy);
  }

  void _paintParticles(
      Canvas canvas, double Function(double) dx, double Function(double) dy) {
    if (particles <= 0) return;
    for (final p in _motes) {
      final t =
          reduced ? 0.0 : (math.sin((ambient + p.phase) * math.pi * 2) + 1) / 2;
      final paint = Paint()
        ..color =
            p.color.withValues(alpha: p.opacity * (1 - 0.65 * t) * particles);
      if (p.blur > 0 && !reduced) {
        paint.maskFilter = MaskFilter.blur(BlurStyle.normal, p.blur);
      }
      canvas.drawCircle(
        Offset(dx(p.x + p.dx * t), dy(p.y + p.dy * t)),
        p.size / 2,
        paint,
      );
    }
  }

  void _paintOrbit(Canvas canvas, Offset center) {
    if (orbit <= 0) return;
    const r = 100.0;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (!reduced) canvas.rotate(ambient * math.pi * 2);
    canvas.scale(reduced ? 1 : 0.92 + 0.08 * orbit);

    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.lavender.withValues(alpha: 0.16 * orbit),
    );

    // The lit quarter: transparent at its tail, violet at its head.
    final rect = Rect.fromCircle(center: Offset.zero, radius: r);
    canvas.drawArc(
      rect,
      math.pi * 1.25,
      math.pi * 0.75,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(
          const Offset(-r, 0),
          const Offset(r, 0),
          [
            colors.lavender.withValues(alpha: 0),
            colors.lavender.withValues(alpha: 0.9 * orbit),
          ],
        ),
    );

    const head = Offset(0, -r);
    canvas.drawCircle(
        head, 7, Paint()..color = _amber500.withValues(alpha: 0.18 * orbit));
    canvas.drawCircle(
        head, 2.4, Paint()..color = colors.gold.withValues(alpha: orbit));
    canvas.restore();
  }

  /// The design's 140×30 polyline, drawn on by stroke length.
  void _paintSparkline(
      Canvas canvas, double w, double h, double Function(double) dy) {
    if (sparkFade <= 0) return;
    const pts = [
      Offset(0, 22),
      Offset(14, 17),
      Offset(24, 20),
      Offset(36, 11),
      Offset(48, 15),
      Offset(58, 15),
      Offset(70, 8),
      Offset(82, 13),
      Offset(94, 13),
      Offset(106, 10),
      Offset(118, 5),
      Offset(130, 9),
      Offset(140, 3),
    ];
    // Fills the 44px slot at the top of the bottom block (44 + 16 + 14 + 6
    // tall), centred on the same axis as the status line and progress bar.
    final origin = Offset((w - 140) / 2, h - dy(92) - 80);

    final path = Path()..moveTo(origin.dx, origin.dy + pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(origin.dx + p.dx, origin.dy + p.dy);
    }

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = colors.lavender.withValues(alpha: 0.8 * 0.7 * sparkFade);

    for (final m in path.computeMetrics()) {
      canvas.drawPath(
          m.extractPath(0, m.length * (reduced ? 1 : spark)), paint);
    }

    if (sparkDot <= 0) return;
    // Overshoots to 1.6 before settling, like the design's dot.
    final s = sparkDot < 0.6
        ? 1.6 * (sparkDot / 0.6)
        : 1.6 - 0.6 * ((sparkDot - 0.6) / 0.4);
    canvas.drawCircle(
      origin + const Offset(140, 3),
      2.6 * (reduced ? 1 : s),
      Paint()..color = colors.gold.withValues(alpha: 0.7 * sparkDot),
    );
  }

  @override
  bool shouldRepaint(covariant _SplashPainter old) => true;
}

/// The design's `io` curve, needed inside the painter where no widget is handy.
class _CostlySplashScreenCurves {
  static double io(double t) => const Cubic(0.65, 0, 0.35, 1).transform(t);
}
