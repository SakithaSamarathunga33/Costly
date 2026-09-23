import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/brand_mark.dart';

/// Launch screen from the design: the app background, one purple bloom, and the
/// mark scaling .85 → 1 with the glow rising behind it over 1000ms. Nothing
/// else — the brand moment is the mark, not a splash banner.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  bool _hasNavigated = false;

  /// Minimum splash duration; also drives the entrance.
  late final AnimationController _gate = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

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

    // Load the account and its transactions while the intro plays, so the wait
    // is the longer of the two rather than their sum.
    Future<void> load() async {
      await authProvider.initialize();
      if (authProvider.isLoggedIn) {
        await txProvider.fetchTransactions(authProvider.userId);
      }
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final entrance = CurvedAnimation(parent: _gate, curve: const Interval(0, 0.72, curve: AppMotion.entrance));

    return Scaffold(
      backgroundColor: colors.background,
      body: Semantics(
        label: 'Costly is starting',
        child: AnimatedBuilder(
          animation: entrance,
          builder: (context, child) {
            final t = entrance.value;
            // Scaffold hands its body loose constraints: without expanding,
            // the Stack shrink-wraps the orb and the mark lands near the top.
            return Stack(
              fit: StackFit.expand,
              alignment: Alignment.center,
              children: [
                Opacity(
                  opacity: 0.7 * t,
                  child: Container(
                    width: 420,
                    height: 420,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          colors.primary.withValues(
                              alpha: colors.isDark ? 0.45 : 0.20),
                          colors.primary.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.62],
                      ),
                    ),
                  ),
                ),
                Opacity(
                  opacity: t,
                  child: Transform.scale(scale: 0.85 + 0.15 * t, child: child),
                ),
              ],
            );
          },
          child: const BrandMark(size: 104, glow: true),
        ),
      ),
    );
  }
}
