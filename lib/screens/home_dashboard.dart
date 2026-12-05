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
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/app_animations.dart';
import '../widgets/notifications_bell.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/quick_action_button.dart';
import '../widgets/feedback/skeleton_loader.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/layout/aurora_backdrop.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/layout/section_header.dart';
import '../widgets/money/balance_hero_card.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/transaction_look.dart';
import '../widgets/money/transaction_tile.dart';
import '../widgets/money/sms_inbox_card.dart';
import '../widgets/money/wallets_card.dart';
import 'main_shell.dart';
import 'transactions_history.dart';
import '../widgets/first_run_checklist.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/progress/progress_bar_with_label.dart';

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

class _HomeDashboardState extends State<HomeDashboard> {
  BalancePeriod _period = BalancePeriod.month;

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
    _loadHideBalance();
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
        load.then((_) {
          return NotificationService().showMonthlyReport(
            transactions: txProvider.allTransactions,
            currencySymbol: authProvider.currencySymbol,
          );
        }).catchError((Object e) => debugPrint('Monthly report: $e'));
        // The providers catch their own fetch errors into `error`.
        unawaited(Provider.of<CategoryProvider>(context, listen: false)
            .fetchCustomCategories(authProvider.userId));
        unawaited(Provider.of<BudgetProvider>(context, listen: false)
            .fetchBudget(authProvider.userId, DateTime.now()));
        // Rows it books are merged into the list (by id, after any fetch in
        // flight) rather than refetching the whole collection.
        final recurring =
            Provider.of<RecurringTransactionProvider>(context, listen: false);
        recurring.fetchAndProcess(authProvider.userId).then((created) async {
          if (created == 0) return;
          await load;
          txProvider.mergeBooked(recurring.lastBooked);
        }).catchError((Object e) => debugPrint('Recurring: $e'));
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

  /// Savings goals, Debts and Wallets: too many for the quick-action row.
  void _showMore(BuildContext context) {
    final colors = context.colors;
    const items = [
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
                Navigator.pushNamed(context, route);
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

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning,';
    if (h < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  String _rowSubtitle(DateTime date, String category) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final recent =
        day == today || day == today.subtract(const Duration(days: 1));
    return '$category · ${DateFormat(recent ? 'h:mm a' : 'EEE, d MMM').format(date)}';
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
    final overallBudget = context.select<BudgetProvider, double?>(
        (b) => b.hasOverallBudget ? b.budget!.overall : null);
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
    final firstName = userName.trim().split(RegExp(r'\s+')).first;
    final initials = userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final booting = txProvider.isLoading && txProvider.transactions.isEmpty;
    final recent = txProvider.recentTransactions;

    if (booting) {
      return Scaffold(
        backgroundColor: colors.background,
        body: const SafeArea(child: HomeSkeleton()),
      );
    }

    return Scaffold(
      backgroundColor: colors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: kGlassNavClearance),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The hero: header and balance straight on the aurora; the
            // sheet's rounded top closes it.
            AuroraHero(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gutter),
                    child: _header(context, picUrl, firstName, initials),
                  ),
                  const SizedBox(height: 18),
                  AuroraBalance(
                    gutter: AppSpacing.gutter,
                    balance: txProvider.lifetimeBalance + opening,
                    series: txProvider.balanceSeries(_period.window,
                        openingBalance: opening),
                    period: _period,
                    onPeriodChanged: (p) => setState(() => _period = p),
                    hidden: _hideBalance,
                    onToggleHidden: _toggleHideBalance,
                    income: txProvider.totalIncome,
                    expenses: txProvider.totalExpenses,
                    onIncomeTap: () =>
                        Navigator.pushNamed(context, '/income_list'),
                    onExpensesTap: () =>
                        Navigator.pushNamed(context, '/expense_list'),
                    changePercent: txProvider.balanceChangePercent(
                        _period.window,
                        openingBalance: opening),
                    changeCaption: switch (_period) {
                      BalancePeriod.week => 'vs last week',
                      BalancePeriod.month => 'vs last month',
                      BalancePeriod.quarter => 'vs 3 months ago',
                      BalancePeriod.year => 'vs last year',
                    },
                    currencySymbol: currencySymbol,
                  ),
                ],
              ),
            ),
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
              child: StaggeredColumn(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _quickActions(context),
                  FirstRunChecklist(
                    hasTransaction: txProvider.allTransactions.isNotEmpty,
                    hasBudget: overallBudget != null,
                    hasCurrency: currencyChosen,
                    onAddTransaction: () =>
                        Navigator.pushNamed(context, '/add_expense'),
                    onSetBudget: () =>
                        Navigator.pushNamed(context, '/budget_settings'),
                    onPickCurrency: () => _openTab(3, '/profile'),
                  ),
                  // Fixed slots below keep the child count constant, so
                  // the stagger does not replay when data loads in.
                  hasManyWallets
                      ? Padding(
                          padding: const EdgeInsets.only(top: _section),
                          child: WalletsCard(hidden: _hideBalance),
                        )
                      : const SizedBox.shrink(),
                  overallBudget != null
                      ? Padding(
                          padding: const EdgeInsets.only(top: _section),
                          child: _budgetCard(context, txProvider.totalExpenses,
                              overallBudget, currencySymbol),
                        )
                      : const SizedBox.shrink(),
                  // Empty unless bank SMS await review.
                  const SmsInboxCard(),
                  Padding(
                    padding: const EdgeInsets.only(top: _section),
                    child: _recent(context, recent, currencySymbol, customCats,
                        walletProvider),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Gap between the sheet's sections.
  static const double _section = 24;

  /// Expense is the one filled action; the rest are neutral circles.
  Widget _quickActions(BuildContext context) {
    return Row(
      // Equal fifths rather than spaceBetween: the cells then share the
      // width instead of being sized by their longest label.
      children: [
        for (final (icon, label, filled, onTap)
            in <(IconData, String, bool, VoidCallback)>[
          (
            Symbols.add_rounded,
            'Expense',
            true,
            () => Navigator.pushNamed(context, '/add_expense'),
          ),
          (
            Symbols.arrow_downward_rounded,
            'Income',
            false,
            () => Navigator.pushNamed(context, '/add_income'),
          ),
          (
            Symbols.bar_chart_rounded,
            'Budget',
            false,
            () => Navigator.pushNamed(context, '/budget_settings'),
          ),
          (
            Symbols.autorenew_rounded,
            'Recurring',
            false,
            () => Navigator.pushNamed(context, '/recurring_transactions'),
          ),
          (
            Symbols.more_horiz_rounded,
            'More',
            false,
            () => _showMore(context),
          ),
        ])
          Expanded(
            child: QuickActionButton(
              icon: icon,
              label: label,
              filled: filled,
              onTap: onTap,
            ),
          ),
      ],
    );
  }

  Widget _recent(
    BuildContext context,
    List<TransactionModel> recent,
    String currencySymbol,
    List<Map<String, dynamic>> customCats,
    WalletProvider walletProvider,
  ) {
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
        if (recent.isEmpty)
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
    String firstName,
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
        const SizedBox(height: 16),
        // One left edge for the greeting, the balance, the chips and the
        // sheet's sections.
        Text(
          '$_greeting ${firstName.isEmpty ? 'there' : firstName}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.titleLarge.copyWith(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary),
        ),
      ],
    );
  }

  Widget _budgetCard(
      BuildContext context, double spent, double limit, String symbol) {
    final over = spent > limit;
    final now = DateTime.now();
    final daysLeft = DateTime(now.year, now.month + 1, 0).day - now.day;
    final left = AppMoneyFormat.currency(symbol, (limit - spent).abs(),
        decimalDigits: 0);
    return AppCard(
      padding: const EdgeInsets.all(18),
      onTap: () => Navigator.pushNamed(context, '/budget_settings'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProgressBarWithLabel(
            label: 'Monthly budget',
            spent: spent,
            limit: limit,
            currencySymbol: symbol,
            statusOverride:
                over ? 'Over by $left' : '$left left · $daysLeft days to go',
          ),
        ],
      ),
    );
  }
}
