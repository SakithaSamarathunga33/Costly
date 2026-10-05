import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'firebase_options.dart';
import 'models/transaction_model.dart';
import 'theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/transaction_provider.dart';
import 'providers/category_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/recurring_transaction_provider.dart';
import 'providers/savings_goal_provider.dart';
import 'providers/debt_provider.dart';
import 'providers/wallet_provider.dart';
import 'services/notification_service.dart';
import 'screens/recurring_transactions_screen.dart';
import 'screens/notification_settings_screen.dart';
import 'screens/savings_goals_screen.dart';
import 'screens/debts_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/register_screen.dart';
import 'screens/login_screen.dart';
import 'screens/add_expense.dart';
import 'screens/add_income.dart';
import 'screens/edit_transaction.dart';
import 'screens/edit_profile.dart';
import 'screens/main_shell.dart';
import 'services/app_lock_service.dart';
import 'services/database_service.dart';
import 'services/session_cleanup.dart';
import 'utils/top_toast.dart';
import 'widgets/app_lock_gate.dart';
import 'widgets/home_widget_updater.dart';
import 'screens/income_list_screen.dart';
import 'screens/expense_list_screen.dart';
import 'screens/budget_settings.dart';
import 'screens/transfer_sheet.dart';
import 'screens/wallets_screen.dart';
import 'screens/categories_screen.dart';
import 'screens/profile.dart' show wipeLocalSession;

Route<dynamic>? generateRoute(RouteSettings settings) {
  switch (settings.name) {
    case '/splash_screen':
      return _slideUpRoute(const CostlySplashScreen());
    case '/home_dashboard':
      return _fadeThroughRoute(const MainShell());
    case '/register_screen':
      return _fadeRoute(const RegisterScreen());
    case '/login_screen':
      return _fadeRoute(const LoginScreen());
    case '/add_expense':
      return _sheetRoute(const AddExpenseScreen());
    case '/add_income':
      return _sheetRoute(const AddIncomeScreen());
    case '/transfer':
      return _sheetRoute(const TransferSheet());
    case '/edit_transaction':
      // Pushed from Home's recent list with the TransactionModel as argument.
      // (It used to be unregistered, so tapping a recent row fell through to the splash.)
      final tx = settings.arguments;
      if (tx is TransactionModel) {
        return _sheetRoute(EditTransactionScreen(transaction: tx));
      }
      return _slideUpRoute(const MainShell());
    case '/transactions_history':
      return _fadeThroughRoute(const MainShell(initialIndex: 1));
    case '/analytics':
      return _fadeThroughRoute(const MainShell(initialIndex: 2));
    case '/profile':
      return _fadeThroughRoute(const MainShell(initialIndex: 3));
    case '/edit_profile':
      return _slideUpRoute(const EditProfileScreen());
    case '/income_list':
      return _slideUpRoute(const IncomeListScreen());
    case '/expense_list':
      return _slideUpRoute(const ExpenseListScreen());
    case '/budget_settings':
      return _slideUpRoute(const BudgetSettingsScreen());
    case '/recurring_transactions':
      return _slideUpRoute(const RecurringTransactionsScreen());
    case '/savings_goals':
      return _slideUpRoute(const SavingsGoalsScreen());
    case '/debts':
      // Argument: the segment to open, e.g. 'paylater'.
      return _slideUpRoute(DebtsScreen(
          initialTab: settings.arguments as String? ?? 'owed_by_me'));
    case '/wallets':
      return _slideUpRoute(const WalletsScreen());
    case '/categories':
      return _slideUpRoute(const CategoriesScreen());
    case '/notification_settings':
      return _slideUpRoute(const NotificationSettingsScreen());
    default:
      return _slideUpRoute(const CostlySplashScreen());
  }
}

/// Modal sheet presented as a route: the screen underneath stays mounted so
/// [SheetScreen] can blur it, and the card slides up with a fade (350ms
/// easeOutQuart) per the motion spec.
PageRouteBuilder<T> _sheetRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    opaque: false,
    barrierColor: Colors.transparent,
    barrierDismissible: false,
    transitionDuration: const Duration(milliseconds: 350),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return FadeTransition(opacity: animation, child: child);
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutQuart,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position:
              Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero)
                  .animate(curved),
          child: child,
        ),
      );
    },
  );
}

PageRouteBuilder<T> _slideUpRoute<T>(Widget page) {
  const duration = Duration(milliseconds: 320);
  const reverseDuration = Duration(milliseconds: 280);
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: duration,
    reverseTransitionDuration: reverseDuration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final secondary = CurvedAnimation(
        parent: secondaryAnimation,
        curve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.09),
          end: Offset.zero,
        ).animate(curved),
        child: FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset.zero,
              end: const Offset(0, -0.035),
            ).animate(secondary),
            child: FadeTransition(
              opacity: Tween<double>(begin: 1, end: 0.94).animate(secondary),
              child: RepaintBoundary(child: child),
            ),
          ),
        ),
      );
    },
  );
}

/// Entry into the [MainShell] tabs (`/home_dashboard`, `/transactions_history`,
/// `/analytics`, `/profile`): a 160ms fade with 8px of horizontal travel. Tab
/// switches themselves happen inside the shell and never push a route.
PageRouteBuilder<T> _fadeThroughRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 160),
    reverseTransitionDuration: const Duration(milliseconds: 140),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      // A plain fade over the full 0..1 range. The route usually replaces the
      // one before it, so there is no outgoing screen to fade out first.
      // Scaling is left out — the nav bar's BackdropFilter rides inside
      // this subtree and re-rasterises the blur on every frame it is scaled.
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          // 8px of horizontal travel, expressed against the page width.
          position:
              Tween<Offset>(begin: const Offset(0.02, 0), end: Offset.zero)
                  .animate(curved),
          child: RepaintBoundary(child: child),
        ),
      );
    },
  );
}

PageRouteBuilder<T> _fadeRoute<T>(Widget page) {
  const duration = Duration(milliseconds: 320);
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: RepaintBoundary(child: child),
      );
    },
  );
}

/// The one place every uncaught error ends up (framework, async, platform).
/// Today it only logs; send it to Crashlytics or Sentry here later and every
/// error source is covered at once.
void reportError(Object error, StackTrace? stack, {String source = 'app'}) {
  debugPrint('[$source] $error\n$stack');
  // TODO(crashlytics): FirebaseCrashlytics.instance.recordError(error, stack);
}

/// Installs the global handlers. Release builds also swap the red error
/// screen for a plain message.
void installErrorHandling() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    reportError(details.exception, details.stack, source: 'flutter');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    reportError(error, stack, source: 'platform');
    return true; // handled: do not crash the app
  };
  if (kReleaseMode) {
    ErrorWidget.builder = (details) => const ColoredBox(
          color: Color(0xFF14111C),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Something went wrong here. Go back and try again.',
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: TextStyle(color: Color(0xFFE9E4F5), fontSize: 15),
              ),
            ),
          ),
        );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  installErrorHandling();
  // The package ships three ~10MB variable fonts and the build tools only
  // tree-shake a font that is referenced somewhere. Without this the two
  // styles the app never uses would be bundled whole.
  MaterialSymbolsBase.forceCompileTimeTreeShaking();
  final themeProvider = ThemeProvider();
  // Independent start-up work runs together instead of one after another.
  await Future.wait([
    Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
    NotificationService().init(),
    themeProvider.init(),
    AppLock.init(),
  ]);
  // Before anything reads Firestore: clearPersistence() only works then.
  await clearFirestoreCacheIfPending();
  unawaited(deleteStatements());
  runApp(ExpenseTrackerApp(themeProvider: themeProvider));
}

final _navigatorKey = GlobalKey<NavigatorState>();

/// Tells the user when the server rejected a write (the app saved it locally
/// first), and refetches so the screen stops showing a row that never landed.
/// Needs an [Overlay] above it for the toast.
class _WriteFailureToaster extends StatefulWidget {
  const _WriteFailureToaster({required this.child});
  final Widget child;

  @override
  State<_WriteFailureToaster> createState() => _WriteFailureToasterState();
}

class _WriteFailureToasterState extends State<_WriteFailureToaster> {
  DateTime? _lastToast;
  Timer? _refetch;

  @override
  void initState() {
    super.initState();
    WriteFailures.notifier.addListener(_onFailure);
  }

  @override
  void dispose() {
    WriteFailures.notifier.removeListener(_onFailure);
    _refetch?.cancel();
    super.dispose();
  }

  void _onFailure() {
    final failure = WriteFailures.notifier.value;
    if (failure == null || !mounted) return;
    // A burst of rejections (a batch, a retry loop) is one toast.
    final now = DateTime.now();
    if (_lastToast == null ||
        now.difference(_lastToast!) > const Duration(seconds: 4)) {
      _lastToast = now;
      showTopToast(context, failure.message, isError: true);
    }
    _refetch?.cancel();
    _refetch = Timer(const Duration(seconds: 1), () {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      if (auth.isLoggedIn) {
        unawaited(
            context.read<TransactionProvider>().fetchTransactions(auth.userId));
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class ExpenseTrackerApp extends StatelessWidget {
  final ThemeProvider themeProvider;
  const ExpenseTrackerApp({super.key, required this.themeProvider});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => TransactionProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ChangeNotifierProvider(create: (_) => RecurringTransactionProvider()),
        ChangeNotifierProvider(create: (_) => SavingsGoalProvider()),
        ChangeNotifierProvider(create: (_) => DebtProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
      ],
      child: HomeWidgetUpdater(
        child: Consumer<ThemeProvider>(
          builder: (context, theme, _) => MaterialApp(
            title: 'COSTLY',
            debugShowCheckedModeBanner: false,
            themeMode: theme.mode,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            initialRoute: '/splash_screen',
            onGenerateRoute: generateRoute,
            // Honour the system font size (accessibility) but cap it so fixed-height
            // rows, chips and the hero card cannot overflow at the extreme settings.
            navigatorKey: _navigatorKey,
            // The Overlay gives the write-failure toast somewhere to live
            // above the navigator.
            builder: (context, child) => Overlay(
              initialEntries: [
                OverlayEntry(
                  builder: (_) => _WriteFailureToaster(
                    child: ListenableBuilder(
                      listenable:
                          Listenable.merge([AppLock.enabled, AppLock.grace]),
                      builder: (_, __) => AppLockGate(
                        enabled: AppLock.enabled.value,
                        authenticate: AppLock.authenticate,
                        onSignOut: () => _signOutFromLock(context),
                        grace: AppLock.grace.value,
                        child: MediaQuery.withClampedTextScaling(
                          minScaleFactor: 1.0,
                          maxScaleFactor: 2.0,
                          child: child!,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The lock screen's way out when the device check cannot pass.
Future<void> _signOutFromLock(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  final wipe = wipeLocalSession(context);
  await auth.logout();
  await wipe;
  _navigatorKey.currentState
      ?.pushNamedAndRemoveUntil('/login_screen', (_) => false);
}
