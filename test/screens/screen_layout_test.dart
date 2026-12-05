import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/debt_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/providers/savings_goal_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/theme_provider.dart';
import 'package:expense_tracker/screens/add_expense.dart';
import 'package:expense_tracker/screens/add_income.dart';
import 'package:expense_tracker/screens/analytics.dart';
import 'package:expense_tracker/screens/budget_settings.dart';
import 'package:expense_tracker/screens/categories_screen.dart';
import 'package:expense_tracker/screens/debts_screen.dart';
import 'package:expense_tracker/screens/expense_list_screen.dart';
import 'package:expense_tracker/screens/home_dashboard.dart';
import 'package:expense_tracker/screens/income_list_screen.dart';
import 'package:expense_tracker/screens/edit_profile.dart';
import 'package:expense_tracker/screens/setup_screen.dart';
import 'package:expense_tracker/screens/main_shell.dart';
import 'package:expense_tracker/screens/transfer_sheet.dart';
import 'package:expense_tracker/screens/wallets_screen.dart';
import 'package:expense_tracker/screens/notification_settings_screen.dart';
import 'package:expense_tracker/screens/recurring_transactions_screen.dart';
import 'package:expense_tracker/screens/splash_screen.dart';
import 'package:expense_tracker/screens/profile.dart';
import 'package:expense_tracker/screens/savings_goals_screen.dart';
import 'package:expense_tracker/screens/sms_inbox_screen.dart';
import 'package:expense_tracker/screens/transactions_history.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/layout/aurora_backdrop.dart';

/// Lays each screen out in both themes and fails on any render exception.
///
/// Catches the constraint mistakes that only show up on a device — a Row with
/// `CrossAxisAlignment.stretch` inside a scroll view, a pinned header whose
/// child is shorter than its extent, a Flexible under an unbounded parent.
// SingleChildWidget, not List<ChangeNotifierProvider>: the raw type erases
// each provider to `dynamic` and nothing resolves at lookup time.
List<SingleChildWidget> _providers() => [
      ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ChangeNotifierProvider<ProfileProvider>(create: (_) => _NoDbProfile()),
      ChangeNotifierProvider(create: (_) => TransactionProvider()),
      ChangeNotifierProvider(create: (_) => CategoryProvider()),
      ChangeNotifierProvider(create: (_) => BudgetProvider()),
      ChangeNotifierProvider(create: (_) => RecurringTransactionProvider()),
      ChangeNotifierProvider(create: (_) => SavingsGoalProvider()),
      ChangeNotifierProvider(create: (_) => DebtProvider()),
      ChangeNotifierProvider(create: (_) => WalletProvider()),
      ChangeNotifierProvider(create: (_) => SmsInboxProvider(supported: false)),
    ];

Widget _host(Widget screen, ThemeData theme, double textScale) => MultiProvider(
      providers: _providers(),
      child: MaterialApp(
        theme: theme,
        home: screen,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: child!,
        ),
      ),
    );

/// The splash calls `initialize`; the real one needs a database, which never
/// answers under a widget test's simulated clock.
class _NoDbProfile extends ProfileProvider {
  @override
  Future<void> initialize() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  final screens = <String, Widget Function()>{
    'home': () => const HomeDashboard(),
    'transactions': () => const TransactionsHistoryScreen(),
    'analytics': () => const AnalyticsScreen(),
    'goals': () => const SavingsGoalsScreen(),
    'debts': () => const DebtsScreen(),
    'recurring': () => const RecurringTransactionsScreen(),
    'budgets': () => const BudgetSettingsScreen(),
    'income list': () => const IncomeListScreen(),
    'expense list': () => const ExpenseListScreen(),
    'profile': () => const ProfileScreen(),
    'edit profile': () => const EditProfileScreen(),
    'notifications': () => const NotificationSettingsScreen(),
    'categories': () => const CategoriesScreen(),
    'sms inbox': () => const SmsInboxScreen(),
    'add expense': () => const AddExpenseScreen(),
    'add income': () => const AddIncomeScreen(),
    'setup': () => const SetupScreen(),
    'shell': () => const MainShell(),
    'wallets': () => const WalletsScreen(),
    'transfer': () => const TransferSheet(),
  };

  for (final entry in screens.entries) {
    // The ThemeData is built inside the test body: AppTypography pulls Inter
    // through google_fonts, which must not be touched outside a test zone.
    // 2.0 is the ceiling main.dart clamps system text scaling to (WCAG 1.4.4),
    // so it is the worst case any real device can produce.
    for (final variant in const [
      ('light', 1.0),
      ('dark', 1.0),
      ('light at 2x text', 2.0),
      ('dark at 2x text', 2.0),
    ]) {
      testWidgets('${entry.key} lays out on ${variant.$1} without exceptions',
          (tester) async {
        final theme =
            variant.$1.startsWith('light') ? AppTheme.light : AppTheme.dark;
        // A phone-sized surface, so overflow shows up rather than being hidden
        // by the 800x600 default.
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(_host(entry.value(), theme, variant.$2));
        // Entrance animations and the ambient orb never settle, so pump a few
        // frames rather than pumpAndSettle.
        await tester.pump(const Duration(milliseconds: 600));
        final Object? e = tester.takeException();
        if (e != null) {
          FlutterError.dumpErrorToConsole(FlutterErrorDetails(exception: e),
              forceReport: true);
        }
        expect(e, isNull);
      });
    }
  }

  /// Home never settles (the ambient orb loops), so drive animations by hand.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('profile sits on the aurora with whole stat labels',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(const ProfileScreen(), AppTheme.light, 1.0));
    await tester.pump(const Duration(milliseconds: 600));

    // A tab: the aurora hero, with no back button.
    expect(find.byType(AuroraHero), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsNothing);
    // Sentence-case group titles, never the old uppercase captions.
    expect(find.text('Money tools'), findsOneWidget);
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('MONEY TOOLS'), findsNothing);
    // .first: the card comes before the settings rows of the same name.
    for (final label in ['Transactions', 'Budgets', 'Goals']) {
      final p = tester.renderObject<RenderParagraph>(find.text(label).first);
      expect(p.didExceedMaxLines, isFalse, reason: label);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the avatar opens Edit profile', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MultiProvider(
      providers: _providers(),
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const HomeDashboard(),
        routes: {'/edit_profile': (_) => const EditProfileScreen()},
      ),
    ));
    await settle(tester);

    await tester.tap(find.bySemanticsLabel('Edit profile'));
    await settle(tester);

    expect(find.byType(EditProfileScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the header bell opens the alert sheet', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_host(const HomeDashboard(), AppTheme.light, 1.0));
    await settle(tester);

    await tester.tap(find.bySemanticsLabel(RegExp('^Notifications')).first);
    await settle(tester);

    expect(find.text('Notifications'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('screens keep their content below the status bar',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Activity draws under the status bar (its aurora does), so its title must
    // still start below the notch.
    const inset = 48.0;
    await tester.pumpWidget(MultiProvider(
      providers: _providers(),
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const MediaQuery(
          data: MediaQueryData(padding: EdgeInsets.only(top: inset)),
          child: TransactionsHistoryScreen(),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 600));

    expect(
        tester.getRect(find.text('Activity')).top, greaterThanOrEqualTo(inset));
  });

  testWidgets('the splash builds its sequence and hands off', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester
        .pumpWidget(_host(const CostlySplashScreen(), AppTheme.light, 1.0));

    // Mid build-up: the wordmark is in, the app theme has not leaked in.
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('COSTLY'), findsOneWidget);
    expect(find.text('Your money. Your control.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Hand-off: the minimum visible time, the exit, then the next route.
    await tester.pump(const Duration(milliseconds: 1900));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.takeException(), isNull);
    expect(find.byType(CostlySplashScreen), findsNothing);
  });

  testWidgets('back in Activity selection mode exits selection, not the tab',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: _providers(),
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const MainShell(initialIndex: 1),
      ),
    ));
    await settle(tester);

    // Enter selection mode through the header's checklist action.
    await tester.tap(find.bySemanticsLabel('Select transactions'));
    await settle(tester);
    expect(find.text('Select all'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await settle(tester);

    expect(find.text('Select all'), findsNothing);
    expect(find.byType(TransactionsHistoryScreen), findsOneWidget);
  });

  test('the splash opens the tab shell once set up, otherwise setup', () {
    expect(CostlySplashScreen.handoffTarget(isSetUp: true), isA<MainShell>());
    expect(
        CostlySplashScreen.handoffTarget(isSetUp: false), isA<SetupScreen>());
  });
}
