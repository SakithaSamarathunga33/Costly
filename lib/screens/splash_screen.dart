import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  bool _hasNavigated = false;

  /// Minimum splash duration + smooth curve (replaces per-tick setState).
  late AnimationController _gateController;

  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  late AnimationController _logoController;
  late Animation<double> _logoScale;
  late Animation<double> _logoOpacity;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOutCubic,
    );
    _fadeController.forward();

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _logoScale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: Curves.easeOutBack),
    );
    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _logoController,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
      ),
    );
    _logoController.forward();

    _gateController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) => _initializeApp());
  }

  Future<void> _initializeApp() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    await Future.wait([
      authProvider.initialize(),
      _gateController.forward(),
    ]);

    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;

    if (authProvider.isLoggedIn) {
      final txProvider =
          Provider.of<TransactionProvider>(context, listen: false);
      await txProvider.fetchTransactions(authProvider.userId);
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/home_dashboard',
        (route) => false,
      );
    } else {
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/login_screen',
        (route) => false,
      );
    }
  }

  @override
  void dispose() {
    _gateController.dispose();
    _fadeController.dispose();
    _logoController.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors.brandGradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 2),
                ScaleTransition(
                  scale: _logoScale,
                  child: FadeTransition(
                    opacity: _logoOpacity,
                    child: Container(
                      width: 120, height: 120,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 30, offset: const Offset(0, 12))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: Image.asset('assets/images/logo2.png', fit: BoxFit.cover),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Text(kAppDisplayName.toUpperCase(),
                    style: AppTypography.displayMoney.copyWith(color: Colors.white, fontSize: 34, letterSpacing: 2)),
                const SizedBox(height: 8),
                Text('Know where your money goes.',
                    style: AppTypography.bodyMedium.copyWith(color: Colors.white.withValues(alpha: 0.8))),
                const Spacer(flex: 3),
                const SizedBox(
                  width: 28, height: 28,
                  child: CircularProgressIndicator(strokeWidth: 2.4, valueColor: AlwaysStoppedAnimation(Colors.white)),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
