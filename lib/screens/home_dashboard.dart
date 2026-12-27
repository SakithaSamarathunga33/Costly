import '../utils/image_url.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/profile_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/debt_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/savings_goal_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../models/transaction_model.dart';
import '../services/notification_service.dart';
import '../utils/top_toast.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/app_animations.dart';
import '../widgets/notifications_bell.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/load_error_state.dart';
import '../widgets/feedback/skeleton_loader.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/layout/section_header.dart';
import '../widgets/money/balance_hero_card.dart';
import '../widgets/money/money_text.dart';
import '../utils/moon_budget.dart';
import '../widgets/layout/moon_sky.dart';
import '../widgets/money/moon_hero.dart';
import '../widgets/money/where_it_went.dart';
import '../widgets/money/transaction_look.dart';
import '../widgets/money/transaction_tile.dart';
import '../widgets/money/sms_inbox_card.dart';
import '../widgets/money/wallets_card.dart';
import 'main_shell.dart';
import 'transactions_history.dart';
import '../widgets/first_run_checklist.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/feedback/tappable.dart';

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

/// Which user the boot fetches below have already run for.
///
/// [MainShell] keeps Home alive across tab switches, but a new shell (a route
/// that replaces it, such as coming back from the splash or opening
/// `/home_dashboard` again) builds HomeDashboard afresh. Without this the six
/// fetches would re-run each time, and the twelve notifyListeners they produce
/// rebuild the whole tree while its entrance animation is still playing.
///
/// Providers are app-scoped and every add/edit/delete updates them in place, so
/// one fetch per session is enough. An empty transaction list also refetches, so
/// logging out (which clears the providers) and back in still loads.
// ponytail: session-scoped flag; move the boot fetch to the splash or shell if
// it ever needs to run once per shell instead.
String? _bootFetchedUserId;

/// What Home does once on open, after the list is loaded: book what recurring
/// templates have fallen due, merge those rows in, then send the monthly
/// report. The report comes last: rows booked on the first open of a month
/// are last month's bills and belong in it. A failed booking is handed to
/// [onRecurringError]; nothing here throws.
@visibleForTesting
Future<void> runHomeBoot({
  required Future<void> load,
  required RecurringTransactionProvider recurring,
  required TransactionProvider transactions,
  required String userId,
  required Future<void> Function(List<TransactionModel> all) report,
  required void Function(String message) onRecurringError,
}) async {
  try {
    await load;
    final created = await recurring.fetchAndProcess(userId);
    if (created > 0) transactions.mergeBooked(recurring.lastBooked);
    final problem = recurring.error;
    if (problem != null) onRecurringError(problem);
  } catch (e) {
    debugPrint('Recurring: $e');
  }
  try {
    await report(transactions.allTransactions);
  } catch (e) {
    debugPrint('Monthly report: $e');
  }
}

class _HomeDashboardState extends State<HomeDashboard>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();

  /// False once the sky has scrolled away, so it stops drawing.
  bool _skySeen = true;

  void _onScroll() {
    final seen = _scroll.offset <
        MoonSky.heightFor(MediaQuery.sizeOf(context).width) * 0.8;
    if (seen != _skySeen) setState(() => _skySeen = seen);
  }

  /// The budget screen can leave another month's budget in the provider.
  Future<void> _openBudget() async {
    await Navigator.pushNamed(context, '/budget_settings');
    if (!mounted) return;
    final now = DateTime.now();
    final budgets = context.read<BudgetProvider>();
    final b = budgets.budget;
    if (b == null || b.year != now.year || b.month != now.month) {
      await budgets.fetchBudget(context.read<ProfileProvider>().userId, now);
    }
  }

  /// Eye toggle on the balance card, remembered across launches.
  bool _hideBalance = false;
  static const _hideBalanceKey = 'hide_balance';

  Future<void> _loadHideBalance() async {
    final prefs = await SharedPreferences.getInstance();
    final hide = prefs.getBool(_hideBalanceKey) ?? false;
    if (mounted && hide != _hideBalance) setState(() => _hideBalance = hide);
  }

  void _toggleHideBalance() {
    setState(() => _hideBalance = !_hideBalance);
    SharedPreferences.getInstance()
        .then((p) => p.setBool(_hideBalanceKey, _hideBalance))
        .catchError((Object e) {
      debugPrint('Hide balance: $e');
      return false;
    });
  }

  void _openTab(int index, String route) {
    final tabs = TabSwitcher.maybeOf(context);
    if (tabs != null) return tabs.select(index);
    Navigator.pushNamed(context, route);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadHideBalance();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final authProvider = Provider.of<ProfileProvider>(context, listen: false);
      final txProvider =
          Provider.of<TransactionProvider>(context, listen: false);
      final alreadyLoaded = _bootFetchedUserId == authProvider.userId &&
          txProvider.transactions.isNotEmpty;
      if (authProvider.isSetUp && !alreadyLoaded) {
        _bootFetchedUserId = authProvider.userId;
        // The splash (or login) already loaded the list; only fetch when it
        // did not, so a cold start reads the collection once.
        final load = txProvider.hasLoaded
            ? Future<void>.value()
            : txProvider.fetchTransactions(authProvider.userId);
        // The providers catch their own fetch errors into `error`.
        unawaited(Provider.of<CategoryProvider>(context, listen: false)
            .fetchCustomCategories(authProvider.userId));
        unawaited(Provider.of<BudgetProvider>(context, listen: false)
            .fetchBudget(authProvider.userId, DateTime.now()));
        // Rows recurring books are merged into the list (by id) rather than
        // refetching the whole collection; the monthly report follows them.
        unawaited(runHomeBoot(
          load: load,
          recurring:
              Provider.of<RecurringTransactionProvider>(context, listen: false),
          transactions: txProvider,
          userId: authProvider.userId,
          // An unread list would make last month look empty.
          report: (all) async {
            if (!txProvider.hasLoaded) return;
            await NotificationService().showMonthlyReport(
              transactions: all,
              currencySymbol: authProvider.currencySymbol,
            );
          },
          onRecurringError: (message) {
            if (mounted) showTopToast(context, message, isError: true);
          },
        ));
        unawaited(Provider.of<SavingsGoalProvider>(context, listen: false)
            .fetchGoals(authProvider.userId));
        unawaited(Provider.of<DebtProvider>(context, listen: false).fetchDebts(
            authProvider.userId,
            currencySymbol: authProvider.currencySymbol));
      }
      // Outside the gate: logout clears the wallets but leaves the
      // transactions flag, so a re-login would otherwise never reload them.
      if (authProvider.isSetUp) {
        unawaited(Provider.of<WalletProvider>(context, listen: false)
            .ensureLoaded(authProvider.userId));
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  /// Home stays alive in the shell, so a rollover while the app sat in the
  /// background is caught here: the month in view moves on, with its budget.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    final tx = context.read<TransactionProvider>();
    final before = tx.selectedMonth;
    tx.syncToCurrentMonth();
    final auth = context.read<ProfileProvider>();
    if (tx.selectedMonth != before && auth.isSetUp) {
      unawaited(context
          .read<BudgetProvider>()
          .fetchBudget(auth.userId, DateTime.now()));
    }
  }

  /// Everything Home's action row has no room for.
  void _showMore(BuildContext context) {
    final colors = context.colors;
    const items = [
      (Symbols.bar_chart_rounded, 'Budget', '/budget_settings'),
      (Symbols.autorenew_rounded, 'Recurring', '/recurring_transactions'),
      (Symbols.savings_rounded, 'Savings goals', '/savings_goals'),
      (Symbols.handshake_rounded, 'Debts', '/debts'),
      (Symbols.account_balance_wallet_rounded, 'Wallets', '/wallets'),
    ];
    showAppBottomSheet<void>(
      context,
      title: 'More',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (icon, label, route) in items)
            Tappable(
              label: label,
              onTap: () {
                Navigator.pop(context);
                if (route == '/budget_settings') {
                  unawaited(_openBudget());
                } else {
                  Navigator.pushNamed(context, route);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Icon(icon, size: 22, color: colors.lavender),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(label,
                          style: AppTypography.labelLarge
                              .copyWith(color: colors.textPrimary)),
                    ),
                    Icon(Symbols.chevron_right_rounded,
                        size: 20, color: colors.textSecondary),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The balance over time, with its chart.
  void _showBalance() {
    var period = BalancePeriod.month;
    showAppBottomSheet<void>(
      context,
      title: 'Balance',
      child: StatefulBuilder(builder: (context, setSheet) {
        final tx = context.watch<TransactionProvider>();
        final opening = context.watch<WalletProvider>().totalOpeningBalance;
        final month = monthMoney(tx.allTransactions, DateTime.now());
        return AuroraBalance(
          gutter: 0,
          balance: tx.lifetimeBalance + opening,
          series: tx.balanceSeries(period.window, openingBalance: opening),
          period: period,
          onPeriodChanged: (p) => setSheet(() => period = p),
          hidden: _hideBalance || tx.loadFailed,
          income: month.income,
          expenses: month.expenses,
          changePercent:
              tx.balanceChangePercent(period.window, openingBalance: opening),
          changeCaption: switch (period) {
            BalancePeriod.week => 'vs last week',
            BalancePeriod.month => 'vs last month',
            BalancePeriod.quarter => 'vs 3 months ago',
            BalancePeriod.year => 'vs last year',
          },
          currencySymbol: context.read<ProfileProvider>().currencySymbol,
        );
      }),
    );
  }

  static final _timeFormat = DateFormat('h:mm a');
  static final _dayFormat = DateFormat('EEE, d MMM');

  String _rowSubtitle(DateTime date, String category) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final recent =
        day == today || day == today.subtract(const Duration(days: 1));
    return '$category · ${(recent ? _timeFormat : _dayFormat).format(date)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Narrow reads: a profile or wallet change no longer rebuilds all of Home.
    final currencySymbol =
        context.select<ProfileProvider, String>((a) => a.currencySymbol);
    final userName = context.select<ProfileProvider, String>((a) => a.userName);
    final picUrl =
        context.select<ProfileProvider, String?>((a) => a.userProfilePicUrl);
    final txProvider = Provider.of<TransactionProvider>(context);
    final now = DateTime.now();
    final overallBudget = context.select<BudgetProvider, double?>((b) =>
        b.hasOverallBudget &&
                b.budget!.year == now.year &&
                b.budget!.month == now.month
            ? b.budget!.overall
            : null);
    final opening =
        context.select<WalletProvider, double>((w) => w.totalOpeningBalance);
    final currencyChosen =
        context.select<ProfileProvider, bool>((a) => a.currencyChosen);
    final hasManyWallets =
        context.select<WalletProvider, bool>((w) => w.hasMany);
    // Wallet names show on transfer rows, so a rename must repaint them.
    context.select<WalletProvider, String>(
        (w) => w.wallets.map((x) => x.name).join(','));
    final walletProvider = context.read<WalletProvider>();
    // Lists can mutate in place, so watch the provider rather than select.
    final customCats = Provider.of<CategoryProvider>(context).customCategories;
    final initials = userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final booting = txProvider.isLoading && txProvider.transactions.isEmpty;
    final loadFailed = txProvider.loadFailed;
    final recent = txProvider.recentTransactions;

    if (booting) {
      return Scaffold(
        backgroundColor: colors.background,
        body: const SafeArea(child: HomeSkeleton()),
      );
    }

    final money = monthMoney(txProvider.allTransactions, now);
    final budget = overallBudget == null
        ? null
        : MoonBudget(spent: money.expenses, limit: overallBudget, now: now);
    // Rs 0 would be a lie while nothing could be read.
    final hidden = _hideBalance || loadFailed;

    return Scaffold(
      backgroundColor: colors.background,
      body: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.only(bottom: kGlassNavClearance),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              // Full while hidden: the phase would give the budget away.
              child:
                  MoonSky(lit: hidden ? 1 : budget?.lit ?? 1, active: _skySeen),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      AppSpacing.gutter,
                      MediaQuery.paddingOf(context).top + 6,
                      AppSpacing.gutter,
                      0),
                  child: _header(context, picUrl, initials),
                ),
                MoonHero(
                  budget: budget,
                  balance: txProvider.lifetimeBalance + opening,
                  currencySymbol: currencySymbol,
                  hidden: hidden,
                  onToggleHidden: _toggleHideBalance,
                  onBudgetTap: _openBudget,
                  onBalanceTap: _showBalance,
                ),
                const SizedBox(height: 22),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
                  child: StaggeredColumn(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _inOut(context, money, currencySymbol, hidden),
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: _actions(context),
                      ),
                      loadFailed
                          ? const SizedBox.shrink()
                          : FirstRunChecklist(
                              hasTransaction:
                                  txProvider.allTransactions.isNotEmpty,
                              hasBudget: overallBudget != null,
                              hasCurrency: currencyChosen,
                              onAddTransaction: () =>
                                  Navigator.pushNamed(context, '/add_expense'),
                              onSetBudget: _openBudget,
                              onPickCurrency: () => _openTab(3, '/profile'),
                            ),
                      // Fixed slots below keep the child count constant, so
                      // the stagger does not replay when data loads in.
                      money.expenses > 0
                          ? Padding(
                              padding: const EdgeInsets.only(top: _section),
                              child: WhereItWent(
                                parts: money.byCategory,
                                currencySymbol: currencySymbol,
                                customCategories: customCats,
                                hidden: hidden,
                                onSeeAll: () => _openTab(2, '/analytics'),
                              ),
                            )
                          : const SizedBox.shrink(),
                      hasManyWallets
                          ? Padding(
                              padding: const EdgeInsets.only(top: _section),
                              child: WalletsCard(hidden: _hideBalance),
                            )
                          : const SizedBox.shrink(),
                      // Empty unless bank SMS await review.
                      const SmsInboxCard(),
                      Padding(
                        padding: const EdgeInsets.only(top: _section),
                        child: _recent(context, recent, currencySymbol,
                            customCats, walletProvider,
                            loadFailed: loadFailed),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Gap between the sections.
  static const double _section = 24;

  /// This month's income and expenses; each opens its list.
  Widget _inOut(
      BuildContext context, MonthMoney money, String symbol, bool hidden) {
    final colors = context.colors;
    Widget side(String label, String sign, double v, Color tone, String route) {
      final amount = hidden
          ? '$symbol ••••'
          : '${v > 0 ? sign : ''}'
              '${AppMoneyFormat.currency(symbol, v, decimalDigits: 0)}';
      return Expanded(
        child: Tappable(
          label: '$label this month, ${hidden ? 'hidden' : amount}',
          minSize: 48,
          radius: AppRadius.md,
          onTap: () => Navigator.pushNamed(context, route),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    style: AppTypography.bodyMedium.copyWith(
                        color: colors.textPrimary.withValues(alpha: 0.75))),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(amount,
                      style: AppTypography.moneyStyle(MoneySize.headline)
                          .copyWith(
                              fontSize: 20,
                              color: hidden ? colors.textPrimary : tone)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(children: [
      side('In', '+', money.income, colors.income, '/income_list'),
      Container(
          width: 1,
          height: 40,
          margin: const EdgeInsets.symmetric(horizontal: 16),
          color: colors.borderStrong),
      side('Out', '−', money.expenses, colors.expense, '/expense_list'),
    ]);
  }

  /// Add expense is the one filled action; income and the rest are round.
  Widget _actions(BuildContext context) {
    final colors = context.colors;
    Widget round(IconData icon, String label, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Tappable(
            label: label,
            minSize: 56,
            radius: AppRadius.full,
            onTap: onTap,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.surface,
                border: Border.all(color: colors.border),
                boxShadow: AppShadows.card(colors),
              ),
              child: Icon(icon, size: 24, color: colors.textPrimary),
            ),
          ),
        );
    return Row(children: [
      Expanded(
        child: Tappable(
          label: 'Add expense',
          minSize: 56,
          radius: AppRadius.full,
          onTap: () => Navigator.pushNamed(context, '/add_expense'),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: colors.primary,
              borderRadius: BorderRadius.circular(AppRadius.full),
              boxShadow: AppShadows.glow(
                  colors.primary.withValues(alpha: colors.isDark ? 0.5 : 0.35)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Symbols.add_rounded, size: 24, color: Colors.white),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Add expense',
                        style: AppTypography.labelLarge
                            .copyWith(fontSize: 16, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      round(Symbols.arrow_downward_rounded, 'Add income',
          () => Navigator.pushNamed(context, '/add_income')),
      round(Symbols.more_horiz_rounded, 'More', () => _showMore(context)),
    ]);
  }

  Widget _recent(
    BuildContext context,
    List<TransactionModel> recent,
    String currencySymbol,
    List<Map<String, dynamic>> customCats,
    WalletProvider walletProvider, {
    bool loadFailed = false,
  }) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          label: 'Recent activity',
          trailingText: 'See all →',
          onTrailingTap: () => _openTab(1, '/transactions_history'),
        ),
        const SizedBox(height: 2),
        if (loadFailed)
          Center(
            child: LoadErrorState(
              title: "Couldn't load your transactions",
              message: 'Your records have not changed.',
              onRetry: () {
                final auth = context.read<ProfileProvider>();
                context
                    .read<TransactionProvider>()
                    .fetchTransactions(auth.userId);
              },
            ),
          )
        else if (recent.isEmpty)
          EmptyState(
            icon: Symbols.add_rounded,
            title: 'No transactions yet.',
            subtitle: 'Start tracking your first\nexpense or income.',
            actionLabel: 'Add transaction',
            onAction: () => Navigator.pushNamed(context, '/add_expense'),
          )
        else
          for (var i = 0; i < recent.length; i++)
            TransactionTile(
              title: recent[i].title,
              subtitle: _rowSubtitle(
                  recent[i].date,
                  recent[i].isTransfer
                      ? transferLabel(recent[i],
                          (id) => walletProvider.byId(id)?.name ?? 'Wallet')
                      : recent[i].category),
              amount: recent[i].amount,
              type: moneyTypeOf(recent[i]),
              icon: transactionIcon(recent[i], customCats),
              iconColor: transactionIconColor(recent[i], customCats, colors),
              currencySymbol: currencySymbol,
              tags: recent[i].tags,
              showDivider: i != recent.length - 1,
              animationDelay: Duration(milliseconds: 70 * i),
              onTap: () => Navigator.pushNamed(context, '/edit_transaction',
                  arguments: recent[i]),
            ),
      ],
    );
  }

  Widget _header(
    BuildContext context,
    String? picUrl,
    String initials,
  ) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // Wordmark artwork per theme: dark ink on paper, white on Midnight.
            Flexible(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Image.asset(
                  colors.isDark
                      ? 'assets/images/logo_dark.png'
                      : 'assets/images/logo_light.png',
                  height: 40,
                  // Decode at display size, not the 492x207 source.
                  cacheHeight:
                      (40 * MediaQuery.devicePixelRatioOf(context)).round(),
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  semanticLabel: 'Costly',
                ),
              ),
            ),
            const SizedBox(width: 10),
            CircleIconButton(
              icon: Symbols.search_rounded,
              label: 'Search transactions',
              glass: true,
              onTap: () {
                TransactionsHistoryScreen.searchRequested.value = true;
                _openTab(1, '/transactions_history');
              },
            ),
            const SizedBox(width: 10),
            // The bell lists what needs attention right now; notification
            // *settings* live in Profile.
            const NotificationsBell(glass: true),
            const SizedBox(width: 10),
            Tappable(
              label: 'Edit profile',
              minSize: 44,
              radius: AppRadius.full,
              onTap: () => Navigator.pushNamed(context, '/edit_profile'),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: colors.pillGradient,
                  border: Border.all(color: colors.surface, width: 2),
                  boxShadow: AppShadows.card(colors),
                  image: picUrl != null
                      ? DecorationImage(
                          image: avatarImage(picUrl),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                alignment: Alignment.center,
                child: picUrl != null
                    ? null
                    : Text(
                        initials.isEmpty ? 'U' : initials,
                        style: AppTypography.titleMedium
                            .copyWith(color: Colors.white),
                      ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
