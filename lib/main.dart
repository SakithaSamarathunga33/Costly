import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'models/transaction_model.dart';
import 'theme/app_theme.dart';
import 'providers/profile_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/transaction_provider.dart';
import 'providers/category_provider.dart';
import 'providers/bank_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/recurring_transaction_provider.dart';
import 'providers/savings_goal_provider.dart';
import 'providers/debt_provider.dart';
import 'providers/sms_inbox_provider.dart';
import 'providers/wallet_provider.dart';
import 'services/notification_service.dart';
import 'screens/recurring_transactions_screen.dart';
import 'screens/notification_settings_screen.dart';
import 'screens/savings_goals_screen.dart';
import 'screens/debts_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/setup_screen.dart';
import 'screens/add_expense.dart';
import 'screens/add_income.dart';
import 'screens/edit_transaction.dart';
import 'screens/edit_profile.dart';
import 'screens/main_shell.dart';
import 'services/app_lock_service.dart';
import 'services/database_service.dart';
import 'services/local_photos.dart';
import 'services/session_cleanup.dart';
import 'services/transaction_service.dart';
import 'utils/top_toast.dart';
import 'widgets/app_lock_gate.dart';
import 'widgets/home_widget_updater.dart';
import 'widgets/sms_auto_adder.dart';
import 'widgets/layout/moon_sky.dart';
import 'screens/income_list_screen.dart';
import 'screens/expense_list_screen.dart';
import 'screens/category_transactions_screen.dart';
import 'screens/budget_settings.dart';
import 'screens/transfer_sheet.dart';
import 'screens/sms_inbox_screen.dart';
import 'screens/wallets_screen.dart';
import 'screens/categories_screen.dart';

Route<dynamic>? generateRoute(RouteSettings settings) {
  switch (settings.name) {
    case '/':
      // Flutter asks for this before '/splash_screen' at launch. A page here
      // would be a second, hidden splash loading everything again.
      return null;
    case '/splash_screen':
      return _fadeRoute(settings, const CostlySplashScreen());
    case '/home_dashboard':
      return _fadeThroughRoute(settings, const MainShell());
    case '/setup':
      return _fadeRoute(settings, const SetupScreen());
    case '/add_expense':
      return _sheetRoute(settings, const AddExpenseScreen());
    case '/add_income':
      return _sheetRoute(settings, const AddIncomeScreen());
    case '/transfer':
      return _sheetRoute(settings, const TransferSheet());
    case '/edit_transaction':
      // Pushed from Home's recent list with the TransactionModel as argument.
      // (It used to be unregistered, so tapping a recent row fell through to the splash.)
      final tx = settings.arguments;
      if (tx is TransactionModel) {
        return _sheetRoute(settings, EditTransactionScreen(transaction: tx));
      }
      return _slideUpRoute(settings, const MainShell());
    case '/transactions_history':
      return _fadeThroughRoute(settings, const MainShell(initialIndex: 1));
    case '/analytics':
      return _fadeThroughRoute(settings, const MainShell(initialIndex: 2));
    case '/profile':
      return _fadeThroughRoute(settings, const MainShell(initialIndex: 3));
    case '/edit_profile':
      return _slideUpRoute(settings, const EditProfileScreen());
    case '/income_list':
      return _slideUpRoute(settings, const IncomeListScreen());
    case '/expense_list':
      return _slideUpRoute(settings, const ExpenseListScreen());
    case '/category_transactions':
      final args = settings.arguments;
      if (args is CategoryTransactionsArgs) {
        return _slideUpRoute(settings, CategoryTransactionsScreen(args: args));
      }
      return _slideUpRoute(settings, const MainShell());
    case '/budget_settings':
      return _slideUpRoute(settings, const BudgetSettingsScreen());
    case '/recurring_transactions':
      return _slideUpRoute(settings, const RecurringTransactionsScreen());
    case '/savings_goals':
      return _slideUpRoute(settings, const SavingsGoalsScreen());
    case '/debts':
      // Argument: the segment to open, e.g. 'paylater'.
      return _slideUpRoute(
          settings,
          DebtsScreen(
              initialTab: settings.arguments as String? ?? 'owed_by_me'));
    case '/wallets':
      return _slideUpRoute(settings, const WalletsScreen());
    case '/sms_inbox':
      return _slideUpRoute(settings, const SmsInboxScreen());
    case '/categories':
      return _slideUpRoute(settings, const CategoriesScreen());
    case '/notification_settings':
      return _slideUpRoute(settings, const NotificationSettingsScreen());
    default:
      return _fadeRoute(settings, const CostlySplashScreen());
  }
}

/// Modal sheet presented as a route: the screen underneath stays mounted so
/// [SheetScreen] can blur it, and the card slides up with a fade (350ms
/// easeOutQuart) per the motion spec.
PageRouteBuilder<T> _sheetRoute<T>(RouteSettings settings, Widget page) {
  return PageRouteBuilder<T>(
    settings: settings,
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

PageRouteBuilder<T> _slideUpRoute<T>(RouteSettings settings, Widget page) {
  const duration = Duration(milliseconds: 320);
  const reverseDuration = Duration(milliseconds: 280);
  return PageRouteBuilder<T>(
    settings: settings,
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
PageRouteBuilder<T> _fadeThroughRoute<T>(RouteSettings settings, Widget page) {
  return PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 160),
    reverseTransitionDuration: const Duration(milliseconds: 140),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      // A plain fade over the full 0..1 range. The route usually replaces the
      // one before it, so there is no outgoing screen to fade out first.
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

PageRouteBuilder<T> _fadeRoute<T>(RouteSettings settings, Widget page) {
  const duration = Duration(milliseconds: 320);
  return PageRouteBuilder<T>(
    settings: settings,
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

/// Runs one start-up task so its failure cannot stop the app from opening.
/// The error is logged with its stack; [onFailure] picks the safe default.
/// True when the task finished.
@visibleForTesting
Future<bool> guardedInit(String name, Future<void> Function() task,
    {FutureOr<void> Function()? onFailure}) async {
  try {
    await task();
    return true;
  } catch (e, stack) {
    reportError(e, stack, source: 'startup:$name');
    await onFailure?.call();
    return false;
  }
}

/// Runs [task], and once more if it throws (a busy plugin at cold start).
@visibleForTesting
Future<void> retryOnce(Future<void> Function() task) async {
  try {
    await task();
  } catch (_) {
    await task();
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
  // Independent start-up work runs together instead of one after another,
  // each guarded: one failing must not leave the app without a window.
  await Future.wait([
    guardedInit('photos', LocalPhotos.init),
    guardedInit('notifications', NotificationService().init),
    guardedInit('theme', themeProvider.init),
    // Fail closed: if the stored lock setting cannot be read (twice), the app
    // stays behind the lock rather than opening to anyone.
    guardedInit('app lock', () => retryOnce(AppLock.init),
        onFailure: AppLock.failClosed),
  ]);
  unawaited(deleteStatements());
  unawaited(MoonSky.preload());
  runApp(ExpenseTrackerApp(themeProvider: themeProvider));
  // After the first frame: the sweep reads receipts from the database, which
  // the splash has no need to wait for.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final sweep = TransactionService();
    unawaited(sweep.sweepOrphanReceipts());
    unawaited(sweep.sweepOrphanPictures());
  });
}

final _navigatorKey = GlobalKey<NavigatorState>();

/// Tells the user when a write could not reach the disk, and refetches so the
/// screen stops showing a row that was never saved.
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
    // A burst of failures is one toast.
    final now = DateTime.now();
    if (_lastToast == null ||
        now.difference(_lastToast!) > const Duration(seconds: 4)) {
      _lastToast = now;
      showTopToast(context, failure.message, isError: true);
    }
    _refetch?.cancel();
    _refetch = Timer(const Duration(seconds: 1), () {
      if (!mounted) return;
      final auth = context.read<ProfileProvider>();
      if (auth.isSetUp) {
        unawaited(
            context.read<TransactionProvider>().fetchTransactions(auth.userId));
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The bank SMS inbox, following the profile's country for as long as the app
/// runs (both providers live at its root).
SmsInboxProvider _smsInboxFor(BuildContext context) {
  final profile = context.read<ProfileProvider>();
  final inbox = SmsInboxProvider(allowed: false);
  void follow() {
    // No profile yet: nothing to read for, and nothing to switch off either.
    if (!profile.isSetUp) return;
    unawaited(inbox.setRegion(profile.userCountry));
  }

  profile.addListener(follow);
  follow();
  return inbox;
}

class ExpenseTrackerApp extends StatelessWidget {
  final ThemeProvider themeProvider;
  const ExpenseTrackerApp({super.key, required this.themeProvider});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => TransactionProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ChangeNotifierProvider(create: (_) => RecurringTransactionProvider()),
        ChangeNotifierProvider(create: (_) => SavingsGoalProvider()),
        ChangeNotifierProvider(create: (_) => DebtProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider(create: (_) => BankProvider()..load()),
        // Off until the profile says the user is in Sri Lanka.
        ChangeNotifierProvider(
            lazy: false, create: (context) => _smsInboxFor(context)),
      ],
      child: SmsAutoAdder(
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
      ),
    );
  }
}
