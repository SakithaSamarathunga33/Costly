import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/brand_mark.dart';

/// Launch screen from the design: brand gradient, pulsing rings around a glass
/// logo tile, growing bars, wordmark + tagline, progress bar with status text.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  bool _hasNavigated = false;

  /// Minimum splash duration; drives the entrance animations and progress bar.
  late final AnimationController _gate =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  /// Looping ambient motion (rings, coins, drifting blobs).
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initializeApp());
  }

  Future<void> _initializeApp() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    if (MediaQuery.disableAnimationsOf(context)) {
      _gate.duration = const Duration(milliseconds: 300);
    }

    // Load the account and its transactions while the intro plays (they used to
    // start only after the intro finished, adding the whole fetch to the wait).
    Future<void> load() async {
      await authProvider.initialize();
      if (authProvider.isLoggedIn) await txProvider.fetchTransactions(authProvider.userId);
    }

    await Future.wait([load(), _gate.forward()]);

    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;
    Navigator.pushNamedAndRemoveUntil(
      context,
      authProvider.isLoggedIn ? '/home_dashboard' : '/login_screen',
      (route) => false,
    );
  }

  @override
  void dispose() {
    _gate.dispose();
    _loop.dispose();
    super.dispose();
  }

  double _interval(double t, double from, double to, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final size = MediaQuery.sizeOf(context);
    const bars = [(16.0, 0.35), (26.0, 0.5), (40.0, 0.7), (30.0, 0.5), (20.0, 0.35)];

    return Scaffold(
      body: AnimatedBuilder(
        animation: Listenable.merge([_gate, _loop]),
        builder: (context, _) {
          final t = _gate.value;
          final loop = _loop.value;
          final mark = _interval(t, 0, 0.3, Curves.easeOutBack);
          final word = _interval(t, 0.125, 0.375);
          final tag = _interval(t, 0.25, 0.48, Curves.easeOut);
          final note = t < 0.375 ? 'Checking your account…' : (t < 0.7 ? 'Syncing your transactions…' : 'Almost there…');

          return Container(
            width: double.infinity,
            height: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(gradient: colors.heroGradient),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  left: -70 + 14 * math.sin(loop * 2 * math.pi),
                  top: 120 - 18 * math.sin(loop * 2 * math.pi),
                  child: _blob(220, 0.07),
                ),
                Positioned(
                  right: -80 - 14 * math.sin(loop * 2 * math.pi),
                  bottom: 90 + 18 * math.sin(loop * 2 * math.pi),
                  child: _blob(260, 0.055),
                ),
                for (final c in const [(0.12, 0.0), (0.30, 0.2), (0.52, 0.46), (0.72, 0.12), (0.88, 0.66)])
                  Positioned(
                    left: size.width * c.$1,
                    bottom: 220 + 120 * ((loop + c.$2) % 1.0),
                    child: Opacity(
                      opacity: (1 - ((loop + c.$2) % 1.0)).clamp(0.0, 1.0) * 0.5,
                      child: Container(width: 9, height: 9, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
                    ),
                  ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 116,
                      height: 116,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          for (var i = 0; i < 3; i++)
                            Builder(builder: (_) {
                              final p = (loop + i / 3) % 1.0;
                              return Transform.scale(
                                scale: 0.7 + 1.6 * p,
                                child: Container(
                                  width: 116,
                                  height: 116,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.4 * (1 - p)), width: 2),
                                  ),
                                ),
                              );
                            }),
                          Transform.scale(
                            scale: 0.55 + 0.45 * mark,
                            child: Opacity(
                              opacity: mark.clamp(0.0, 1.0),
                              child: const BrandMark(size: 84),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 34),
                    SizedBox(
                      height: 44,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = 0; i < bars.length; i++) ...[
                            if (i > 0) const SizedBox(width: 5),
                            Container(
                              width: 9,
                              height: 6 + (bars[i].$1 - 6) * _interval(t, 0.31 + i * 0.04, 0.52 + i * 0.04),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: bars[i].$2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Opacity(
                      opacity: word,
                      child: Transform.translate(
                        offset: Offset(0, 16 * (1 - word)),
                        child: Text(
                          'Costly',
                          style: AppTypography.displayMoney.copyWith(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.8, color: Colors.white),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Opacity(
                      opacity: tag * 0.85,
                      child: Text('Know where your money goes.',
                          style: AppTypography.labelMedium.copyWith(fontSize: 14, fontWeight: FontWeight.w500, color: Colors.white)),
                    ),
                  ],
                ),
                Positioned(
                  bottom: 74,
                  child: Container(
                    width: 160,
                    height: 5,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.40),
                          blurRadius: 8,
                          spreadRadius: 0,
                        ),
                      ],
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: _interval(t, 0.08, 1, Curves.easeOutCubic),
                        child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999))),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 46,
                  child: Text(note,
                      style: AppTypography.labelMedium.copyWith(fontSize: 12, letterSpacing: 0.4, color: Colors.white.withValues(alpha: 0.7))),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _blob(double d, double alpha) => Container(
        width: d,
        height: d,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: alpha)),
      );
}
