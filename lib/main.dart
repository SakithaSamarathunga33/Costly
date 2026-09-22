import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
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
import 'services/notification_service.dart';
import 'screens/recurring_transactions_screen.dart';
import 'screens/notification_settings_screen.dart';
import 'screens/savings_goals_screen.dart';
import 'screens/debts_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/home_dashboard.dart';
import 'screens/register_screen.dart';
import 'screens/login_screen.dart';
import 'screens/add_expense.dart';
import 'screens/add_income.dart';
import 'screens/edit_transaction.dart';
import 'screens/transactions_history.dart';
import 'screens/analytics.dart';
import 'screens/profile.dart';
import 'screens/edit_profile.dart';
import 'screens/income_list_screen.dart';
import 'screens/expense_list_screen.dart';
import 'screens/budget_settings.dart';

Route<dynamic>? generateRoute(RouteSettings settings) {
  switch (settings.name) {
    case '/splash_screen':
      return _slideUpRoute(const SplashScreen());
    case '/home_dashboard':
      return _fadeThroughRoute(const HomeDashboard());
    case '/register_screen':
      return _fadeRoute(const RegisterScreen());
    case '/login_screen':
      return _fadeRoute(const LoginScreen());
    case '/add_expense':
      return _slideUpRoute(const AddExpenseScreen());
    case '/add_income':
      return _slideUpRoute(const AddIncomeScreen());
    case '/edit_transaction':
      // Pushed from Home's recent list with the TransactionModel as argument.
      // (It used to be unregistered, so tapping a recent row fell through to the splash.)
      final tx = settings.arguments;
      if (tx is TransactionModel) {
        return _slideUpRoute(EditTransactionScreen(transaction: tx));
      }
      return _slideUpRoute(const HomeDashboard());
    case '/transactions_history':
      return _fadeThroughRoute(const TransactionsHistoryScreen());
    case '/analytics':
      return _fadeThroughRoute(const AnalyticsScreen());
    case '/profile':
      return _fadeThroughRoute(const ProfileScreen());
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
      return _slideUpRoute(const DebtsScreen());
    case '/notification_settings':
      return _slideUpRoute(const NotificationSettingsScreen());
    default:
      return _slideUpRoute(const SplashScreen());
  }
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

/// Material fade-through: used between the four nav-bar destinations, which are
/// peers rather than parent/child — a vertical slide there reads as "deeper".
/// Outgoing fades out first, incoming fades in while scaling 0.94 -> 1.
PageRouteBuilder<T> _fadeThroughRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 300),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final incoming = CurvedAnimation(
        parent: animation,
        // Hold until the outgoing screen has mostly faded, then come in.
        curve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
        reverseCurve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
      );
      final outgoing = CurvedAnimation(
        parent: secondaryAnimation,
        curve: const Interval(0, 0.35, curve: Curves.easeOut),
      );
      return FadeTransition(
        opacity: Tween<double>(begin: 1, end: 0).animate(outgoing),
        child: FadeTransition(
          opacity: incoming,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1).animate(incoming),
            child: RepaintBoundary(child: child),
          ),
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

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeProvider = ThemeProvider();
  // Independent start-up work runs together instead of one after another.
  await Future.wait([
    Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
    NotificationService().init(),
    themeProvider.init(),
  ]);
  runApp(ExpenseTrackerApp(themeProvider: themeProvider));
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
      ],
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
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.0,
            maxScaleFactor: 1.3,
            child: child!,
          ),
        ),
      ),
    );
  }
}
