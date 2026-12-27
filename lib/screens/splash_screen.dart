import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/profile_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/feedback/load_error_state.dart';
import '../widgets/layout/moon_sky.dart';
import 'home_dashboard.dart';
import 'main_shell.dart';
import 'setup_screen.dart';

/// The loading page: the first moment of Home's night
/// (`docs/design/moon/splash/`).
///
/// The moon is the loading bar. It opens as a thin crescent, its light grows
/// while the data loads and it is full only once everything is ready. Then the
/// words fade and the moon glides to where Home has it. It is Home's own moon
/// (`MoonSky`'s painting), full as Home's is when it opens, so the change of
/// screen cannot be seen.
class CostlySplashScreen extends StatefulWidget {
  const CostlySplashScreen({super.key});

  /// Where the splash hands off: the tab shell, never a bare tab screen,
  /// which would arrive without the nav bar.
  @visibleForTesting
  static Widget handoffTarget({required bool isSetUp}) =>
      isSetUp ? const MainShell() : const SetupScreen();

  /// The share of the moon that is lit: [intro] (0-1) brings most of it,
  /// [wait] a little more for as long as loading lasts, and only [ready] (0-1)
  /// fills it, so a full moon always means done.
  @visibleForTesting
  static double litFor(double intro, double wait, double ready) {
    final loading = 0.03 + 0.62 * intro + 0.2 * wait;
    return loading + (1 - loading) * ready;
  }

  /// Where the moon hangs while loading.
  @visibleForTesting
  static Rect moonRect(Size size) => Rect.fromCircle(
      center: Offset(size.width / 2, size.height * 0.36),
      // As large as Home's; a landscape phone has less room.
      radius: math.min(size.width * 0.26, size.height * 0.24));

  @override
  State<CostlySplashScreen> createState() => _CostlySplashScreenState();
}

class _CostlySplashScreenState extends State<CostlySplashScreen>
    with TickerProviderStateMixin {
  /// The build-up; every element is an interval of it, in milliseconds.
  static const _introMs = 1900;

  /// Where [_intro] rests after a failed load: a crescent, faint clouds.
  static const _dimmed = 0.36;
  late final AnimationController _intro = AnimationController(
      vsync: this, duration: const Duration(milliseconds: _introMs));

  /// Keeps the light creeping on while a slow load lasts.
  late final AnimationController _wait =
      AnimationController(vsync: this, duration: const Duration(seconds: 8));

  /// Drifting clouds and twinkling stars, at Home's pace.
  late final AnimationController _drift =
      AnimationController(vsync: this, duration: const Duration(minutes: 4));

  /// The moon fills: everything has loaded.
  late final AnimationController _ready = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 550));

  /// The hand-over, on the next route's own clock so the glide and the fade
  /// cannot drift apart: [_restMs] standing still while the next screen is
  /// built, [_glideMs] of the moon moving alone, then the fade.
  static const _restMs = 180;
  static const _glideMs = 800;
  static const _fadeMs = 360;
  PageRoute<void>? _next;
  Animation<double>? get _handoff => _next?.animation;

  /// 0-1 along the hand-over. A new route spends its first frame offstage,
  /// where its animation reads as finished (Flutter lays it out for heroes);
  /// that is not an arrival.
  double get _handoffValue {
    final next = _next;
    return next == null || next.offstage ? 0 : next.animation?.value ?? 0;
  }

  double get _exit =>
      ((_handoffValue * (_restMs + _glideMs + _fadeMs) - _restMs) / _glideMs)
          .clamp(0.0, 1.0);

  Listenable get _sky =>
      Listenable.merge([_intro, _wait, _drift, _ready, _handoff]);

  ui.FragmentShader? _shader;
  bool _reduced = false;

  /// Shown when loading outlasts the build-up by a good while.
  bool _slow = false;
  Timer? _slowTimer;

  /// First launch: setup has a moonrise of its own, so this moon sets.
  bool _toSetup = false;

  /// The saved profile could not be read. The splash stops here with a Retry
  /// instead of handing off: setup would overwrite the real profile.
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _shader = MoonSky.shader();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    _intro.dispose();
    _wait.dispose();
    _drift.dispose();
    _ready.dispose();
    _shader?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!mounted) return;
    // The moon's artwork, started by `main`; loading never waits for it.
    unawaited(_loadMoon());
    _build();
    await _loadAndEnter(Duration(milliseconds: _reduced ? 300 : _introMs));
  }

  /// Builds the page up, from wherever it stands (Retry starts it dimmed).
  void _build() {
    _slowTimer?.cancel();
    _slowTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted) setState(() => _slow = true);
    });
    if (_reduced) {
      _intro.value = 1;
      return;
    }
    _drift.repeat();
    unawaited(_intro.forward().then((_) {
      if (mounted && !_failed) _wait.forward();
    }));
  }

  /// Loading stopped: the light sinks back to a crescent and all is still.
  void _dim() {
    _drift.stop();
    _wait.value = 0;
    _intro.animateTo(_dimmed,
        duration: _reduced ? Duration.zero : AppMotion.cinematic,
        curve: AppMotion.morph);
  }

  Future<void> _loadMoon() async {
    if (_shader != null) return;
    await MoonSky.preload();
    if (mounted) setState(() => _shader ??= MoonSky.shader());
  }

  /// Loads what Home needs, then hands off. A profile that cannot be read
  /// stops on [LoadErrorState]; Retry runs this again.
  Future<void> _loadAndEnter(Duration minVisible) async {
    final auth = Provider.of<ProfileProvider>(context, listen: false);
    final tx = Provider.of<TransactionProvider>(context, listen: false);
    final wallets = Provider.of<WalletProvider>(context, listen: false);
    // Null in tests that do not go on to Home.
    final categories = Provider.of<CategoryProvider?>(context, listen: false);
    final budgets = Provider.of<BudgetProvider?>(context, listen: false);
    Future<void> load() async {
      await auth.initialize();
      if (auth.isSetUp) {
        // Independent reads, so they run together. The splash owns the one
        // cold-start transactions fetch; Home skips it once this has loaded.
        await Future.wait([
          tx.fetchTransactions(auth.userId),
          wallets.fetch(auth.userId),
          // What Home shows first, so it does not redraw as they come in.
          if (categories != null) categories.fetchCustomCategories(auth.userId),
          if (budgets != null) budgets.fetchBudget(auth.userId, DateTime.now()),
        ]);
        HomeDashboard.primedUserId = auth.userId;
      }
    }

    await Future.wait([load(), Future<void>.delayed(minVisible)]);
    if (!mounted) return;

    _slowTimer?.cancel();
    if (auth.loadFailed) {
      setState(() {
        _failed = true;
        _slow = false;
      });
      _dim();
      return;
    }
    if (_reduced) {
      _ready.value = 1;
    } else {
      setState(() => _toSetup = !auth.isSetUp);
      await _ready.forward();
    }
    if (!mounted) return;
    // Nothing the next screen would cover needs to keep moving.
    _drift.stop();
    _wait.stop();
    final route =
        _handoffRoute(CostlySplashScreen.handoffTarget(isSetUp: auth.isSetUp));
    unawaited(Navigator.of(context).pushAndRemoveUntil(route, (_) => false));
    if (!_reduced) setState(() => _next = route);
  }

  void _retry() {
    if (!_failed) return; // a second tap before the button has gone
    setState(() => _failed = false);
    _build();
    unawaited(_loadAndEnter(Duration.zero));
  }

  /// With animations off the moon never moved, and the two just dissolve.
  PageRouteBuilder<void> _handoffRoute(Widget page) {
    final hold = _reduced ? 0 : _restMs + _glideMs;
    return PageRouteBuilder<void>(
      pageBuilder: (_, __, ___) => page,
      transitionDuration: Duration(milliseconds: hold + _fadeMs),
      transitionsBuilder: (_, animation, __, child) => _Arrival(
        animation: animation,
        from: hold / (hold + _fadeMs),
        child: child,
      ),
    );
  }

  /// Progress of one part of the build-up.
  double _phase(int startMs, int durationMs,
          [Curve curve = AppMotion.standard]) =>
      curve.transform(
          ((_intro.value * _introMs - startMs) / durationMs).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = colors.isDark ? 'dark' : 'light';
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final cache = (size.width * dpr).round();
    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/home/moon_splash_$theme.webp',
            fit: BoxFit.fill,
            cacheWidth: cache > 0 ? cache : null,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            // Rises out of Android's plain launch colour.
            frameBuilder: (context, child, frame, sync) => AnimatedOpacity(
              opacity: frame == null && !sync ? 0 : 1,
              duration: AppMotion.of(context, AppMotion.premium),
              child: child,
            ),
          ),
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _sky,
              builder: (context, _) => CustomPaint(painter: _painter(colors)),
            ),
          ),
          if (_failed)
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                child: LoadErrorState(
                  title: "Couldn't open your data",
                  message: 'Nothing was changed. Try again, or restart Costly.',
                  onRetry: _retry,
                ),
              ),
            )
          else
            Positioned(
              left: AppSpacing.xxl,
              right: AppSpacing.xxl,
              top: size.height * 0.61,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_intro, _handoff]),
                  builder: (context, _) => _words(colors, dpr),
                ),
              ),
            ),
        ],
      ),
    );
  }

  _SplashPainter _painter(AppColors colors) => _SplashPainter(
        colors: colors,
        shader: _shader,
        topInset: MediaQuery.paddingOf(context).top,
        lit: CostlySplashScreen.litFor(_phase(150, 1700, AppMotion.morph),
            Curves.easeOutCubic.transform(_wait.value), _ready.value),
        moon: _phase(0, 700),
        stars: _phase(300, 1100),
        clouds: _phase(250, 1300),
        drift: _drift.value,
        // A slow turn that comes to rest where Home's surface starts.
        turn: MoonSky.openingTurn +
            0.10 * (1 - _phase(0, _introMs)) +
            0.03 * (1 - AppMotion.morph.transform(_exit)),
        exit: AppMotion.morph.transform(_exit),
        setting: _toSetup,
      );

  /// The mark, the name and the tagline, then one quiet line at the foot.
  Widget _words(AppColors colors, double dpr) {
    final gone = 1 - (_exit / 0.35).clamp(0.0, 1.0);
    Widget rise(double t, Widget child) => Opacity(
          opacity: t * gone,
          child: Transform.translate(
              offset: Offset(0, _reduced ? 0 : 12 * (1 - t)), child: child),
        );
    const markHeight = 58.0;
    return Column(
      children: [
        // Shrinks rather than overflows: landscape, or 2x text.
        Flexible(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: Column(
              children: [
                rise(
                  _phase(700, 600),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // The mark alone: the left part of the logo artwork,
                      // whose name and strapline are too small here.
                      ClipRect(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          widthFactor: 0.352,
                          child: Image.asset(
                            colors.isDark
                                ? 'assets/images/logo_dark.png'
                                : 'assets/images/logo_light.png',
                            height: markHeight,
                            cacheHeight: (markHeight * dpr).round(),
                            filterQuality: FilterQuality.high,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('Costly',
                          style: AppTypography.displayLarge.copyWith(
                              fontSize: 38,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                rise(
                  _phase(950, 550),
                  Text('Your money. Your control.',
                      style: AppTypography.bodyLarge.copyWith(
                          color: colors.textPrimary.withValues(alpha: 0.75))),
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        Flexible(
          flex: 2,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: rise(
                  _phase(1200, 500),
                  AnimatedSwitcher(
                    duration: AppMotion.of(context, AppMotion.normal),
                    child: Semantics(
                      key: ValueKey(_slow),
                      liveRegion: true,
                      child: Text(
                        _slow ? 'Almost ready' : 'Loading your finances',
                        style: AppTypography.bodySmall.copyWith(
                            color: colors.textPrimary.withValues(alpha: 0.7)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The next screen's way in: built at once but unseen until [from], then faded
/// in as one still picture, and only then set moving. So the glide never
/// shares a frame with building it, and the fade draws a single image instead
/// of the whole page each time.
class _Arrival extends StatefulWidget {
  const _Arrival(
      {required this.animation, required this.from, required this.child});

  final Animation<double> animation;
  final double from;
  final Widget child;

  @override
  State<_Arrival> createState() => _ArrivalState();
}

class _ArrivalState extends State<_Arrival> {
  final _picture = SnapshotController(allowSnapshotting: true);
  bool _arrived = false;
  late final _fade = CurvedAnimation(
      parent: widget.animation,
      curve: Interval(widget.from, 1, curve: AppMotion.standard));

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus status) {
    // Offstage, on the first frame, it reads as completed too.
    if (status != AnimationStatus.completed ||
        _arrived ||
        (ModalRoute.of(context)?.offstage ?? false)) {
      return;
    }
    setState(() {
      _arrived = true;
      _picture.allowSnapshotting = false;
    });
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    _fade.dispose();
    _picture.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _fade,
        child: SnapshotWidget(
          controller: _picture,
          mode: SnapshotMode.permissive,
          // Unseen, so it must not take a tap either.
          child: IgnorePointer(
            ignoring: !_arrived,
            child: TickerMode(enabled: _arrived, child: widget.child),
          ),
        ),
      );
}

/// Stars, halo, moon and clouds, all through `MoonSky`'s own painting so they
/// end exactly as Home begins.
class _SplashPainter extends CustomPainter {
  _SplashPainter({
    required this.colors,
    required this.shader,
    required this.topInset,
    required this.lit,
    required this.moon,
    required this.stars,
    required this.clouds,
    required this.drift,
    required this.turn,
    required this.exit,
    required this.setting,
  });

  final AppColors colors;

  /// Null until the artwork has loaded; then only the moon is missing.
  final ui.FragmentShader? shader;
  final double topInset;
  final double lit;

  /// How far each has faded in, 0-1.
  final double moon;
  final double stars;
  final double clouds;

  /// 0-1 over Home's four-minute loop.
  final double drift;
  final double turn;

  /// 0-1, eased: the moon's way to Home, or below the clouds when [setting].
  final double exit;
  final bool setting;

  /// The splash's own few, around the centred moon; Home's nine stay on.
  static const _extra = [
    (0.10, 0.07, 0.8),
    (0.27, 0.12, 1.0),
    (0.72, 0.05, 0.7),
    (0.86, 0.13, 1.1),
    (0.93, 0.27, 0.7),
    (0.06, 0.31, 0.8),
    (0.80, 0.33, 0.6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final from = CostlySplashScreen.moonRect(size);
    final to = setting
        ? from.translate(0, size.height * 0.2)
        : MoonSky.moonRect(w, topInset);
    final disc = Rect.lerp(from, to, exit)!;
    final leaving = setting ? 1 - exit : 1.0;
    canvas.clipRect(Offset.zero & size);

    // Winds back to where Home's own loop starts, however long it took.
    final homeward = drift * (1 - exit);
    MoonSky.paintStars(canvas, w, topInset, homeward, colors,
        opacity: stars * leaving);
    if (colors.isDark) {
      for (final (i, (x, y, r)) in _extra.indexed) {
        // Each comes out a moment after the one before.
        final out = (stars * 2 - i / _extra.length).clamp(0.0, 1.0);
        final glow =
            0.5 + 0.5 * math.sin((drift * 40 + i * 0.29) * 2 * math.pi);
        canvas.drawCircle(
            Offset(x * w, y * size.height),
            r,
            Paint()
              ..color = Color.fromRGBO(
                  237, 232, 250, (0.35 + 0.45 * glow) * out * (1 - exit)));
      }
    }

    final shader = this.shader;
    if (shader != null && moon > 0) {
      _faded(canvas, disc.inflate(disc.width * 0.4), moon * leaving, () {
        MoonSky.paintHalo(canvas, disc, lit, colors);
        MoonSky.paintGlow(canvas, disc, lit, colors);
      });
    }

    // The strips travel with the moon, at Home's distance from it by the end.
    final rise = (1 - clouds) * size.height * 0.04;
    MoonSky.paintClouds(canvas, size, colors,
        front: false,
        shift: homeward,
        width: w * 2,
        centre: disc.center.dy + w * (0.14 - 0.08 * exit) + rise,
        lit: lit,
        opacity: clouds * leaving);

    if (shader != null && moon > 0) {
      _faded(canvas, disc.inflate(2), moon * leaving,
          () => MoonSky.paintMoon(canvas, disc, shader, lit, turn, colors));
    }

    // Two layers make the bank under the loading moon; one goes on to Home.
    MoonSky.paintClouds(canvas, size, colors,
        front: true,
        shift: 0.72 + 2 * drift,
        width: w * 2.1,
        centre: from.bottom + w * 0.06 + rise + exit * size.height * 0.12,
        lit: lit,
        opacity: clouds * (1 - exit));
    MoonSky.paintClouds(canvas, size, colors,
        front: true,
        shift: MoonSky.openingCloudShift + 2 * homeward,
        width: w * 1.5,
        centre: disc.bottom + w * (-0.02 - 0.03 * exit) + rise * 1.6,
        lit: lit,
        opacity: clouds * leaving);
  }

  /// Draws at [opacity]; a layer only while it is not fully there.
  void _faded(Canvas canvas, Rect bounds, double opacity, VoidCallback draw) {
    if (opacity >= 1) return draw();
    canvas.saveLayer(bounds, Paint()..color = Color.fromRGBO(0, 0, 0, opacity));
    draw();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SplashPainter old) => true;
}
