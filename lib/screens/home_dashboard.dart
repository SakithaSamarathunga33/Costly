import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/debt_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/savings_goal_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../widgets/app_animations.dart';
import '../widgets/app_menu_drawer.dart';
import '../widgets/notifications_bell.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/quick_action_button.dart';
import '../widgets/feedback/skeleton_loader.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/layout/ambient_orb.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/section_header.dart';
import '../widgets/money/balance_hero_card.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/stat_card.dart';
import '../widgets/money/transaction_tile.dart';
import '../widgets/progress/progress_bar_with_label.dart';
import '../widgets/root_back_handler.dart';

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

/// Which user the boot fetches below have already run for.
///
/// The nav bar navigates with pushReplacementNamed, so HomeDashboard is built
/// from scratch on every visit to the Home tab. Without this the six fetches
/// re-ran on each tap, and the twelve notifyListeners they produce rebuilt the
/// whole tree while its entrance animation was still playing.
///
/// Providers are app-scoped and every add/edit/delete updates them in place, so
/// one fetch per session is enough. An empty transaction list also refetches, so
/// logging out (which clears the providers) and back in still loads.
// ponytail: session-scoped flag; give the four tabs a persistent IndexedStack
// shell if screen re-creation ever needs solving properly.
String? _bootFetchedUserId;

class _HomeDashboardState extends State<HomeDashboard> {
  BalancePeriod _period = BalancePeriod.month;

  /// The header is built from this State's context, which sits *above* the
  /// Scaffold, so `Scaffold.of` cannot find it. The key reaches the state
  /// directly instead.
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final txProvider =
          Provider.of<TransactionProvider>(context, listen: false);
      final alreadyLoaded = _bootFetchedUserId == authProvider.userId &&
          txProvider.transactions.isNotEmpty;
      if (authProvider.isLoggedIn && !alreadyLoaded) {
        _bootFetchedUserId = authProvider.userId;
        txProvider.fetchTransactions(authProvider.userId);
        Provider.of<CategoryProvider>(context, listen: false)
            .fetchCustomCategories(authProvider.userId);
        Provider.of<BudgetProvider>(context, listen: false)
            .fetchBudget(authProvider.userId, DateTime.now());
        Provider.of<RecurringTransactionProvider>(context, listen: false)
            .fetchAndProcess(authProvider.userId);
        Provider.of<SavingsGoalProvider>(context, listen: false)
            .fetchGoals(authProvider.userId);
        Provider.of<DebtProvider>(context, listen: false)
            .fetchDebts(authProvider.userId);
      }
    });
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning,';
    if (h < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  /// Signed percentage change against the same figure last month; null when
  /// there is nothing to compare against.
  double? _delta(double now, double before) {
    if (before <= 0) return null;
    return (now - before) / before * 100;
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
    final authProvider = Provider.of<AuthProvider>(context);
    final currencySymbol = authProvider.currencySymbol;
    final txProvider = Provider.of<TransactionProvider>(context);
    final budgetProvider = Provider.of<BudgetProvider>(context);
    final customCats = Provider.of<CategoryProvider>(context).customCategories;
    final month = txProvider.selectedMonth;
    final prevMonth = DateTime(month.year, month.month - 1, 1);
    final prevLabel = DateFormat('MMM').format(prevMonth);
    final firstName = authProvider.userName.trim().split(RegExp(r'\s+')).first;
    final initials = authProvider.userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final booting = txProvider.isLoading && txProvider.transactions.isEmpty;
    final recent = txProvider.recentTransactions;

    return RootBackHandler(
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: colors.background,
        endDrawer: const AppMenuDrawer(),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Home is the only screen with the drifting orb.
            const AmbientOrb(left: -100, top: -140, diameter: 440, drift: true),
            SafeArea(
              child: booting
                  ? const HomeSkeleton()
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 6,
                          AppSpacing.gutter, kGlassNavClearance),
                      child: StaggeredColumn(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _header(context, authProvider, firstName, initials),
                          Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: BalanceHeroCard(
                              balance: txProvider.lifetimeBalance,
                              series: txProvider.balanceSeries(_period.window),
                              period: _period,
                              onPeriodChanged: (p) =>
                                  setState(() => _period = p),
                              changePercent: txProvider
                                  .balanceChangePercent(_period.window),
                              changeCaption: switch (_period) {
                                BalancePeriod.week => 'this week',
                                BalancePeriod.month => 'this month',
                                BalancePeriod.quarter => 'over 3 months',
                                BalancePeriod.year => 'this year',
                              },
                              currencySymbol: currencySymbol,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 18),
                            // IntrinsicHeight, not CrossAxisAlignment.stretch:
                            // the row lives in a vertical scroll view, so
                            // stretching would ask for an infinite height.
                            child: IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: StatCard(
                                      label: 'Income',
                                      amount: txProvider.totalIncome,
                                      currencySymbol: currencySymbol,
                                      tone: colors.income,
                                      icon: Symbols.south_west_rounded,
                                      colorDelta: true,
                                      deltaPercent: _delta(
                                          txProvider.totalIncome,
                                          txProvider.totalForMonth(
                                              prevMonth, 'income')),
                                      deltaCaption: 'vs $prevLabel',
                                      onTap: () => Navigator.pushNamed(
                                          context, '/income_list'),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: StatCard(
                                      label: 'Expenses',
                                      amount: txProvider.totalExpenses,
                                      currencySymbol: currencySymbol,
                                      tone: colors.expense,
                                      icon: Symbols.north_east_rounded,
                                      deltaPercent: _delta(
                                          txProvider.totalExpenses,
                                          txProvider.totalForMonth(
                                              prevMonth, 'expense')),
                                      deltaCaption: 'vs $prevLabel',
                                      onTap: () => Navigator.pushNamed(
                                          context, '/expense_list'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(
                                top: 18, left: 6, right: 6),
                            // Equal quarters rather than spaceBetween: the
                            // cells then share the width instead of being
                            // sized by their longest label.
                            child: Row(
                              children: [
                                Expanded(
                                  child: QuickActionButton(
                                    icon: Symbols.add_rounded,
                                    label: 'Income',
                                    onTap: () => Navigator.pushNamed(
                                        context, '/add_income'),
                                  ),
                                ),
                                Expanded(
                                  child: QuickActionButton(
                                    icon: Symbols.remove_rounded,
                                    label: 'Expense',
                                    onTap: () => Navigator.pushNamed(
                                        context, '/add_expense'),
                                  ),
                                ),
                                Expanded(
                                  child: QuickActionButton(
                                    icon: Symbols.target_rounded,
                                    label: 'Budget',
                                    onTap: () => Navigator.pushNamed(
                                        context, '/budget_settings'),
                                  ),
                                ),
                                Expanded(
                                  child: QuickActionButton(
                                    icon: Symbols.repeat_rounded,
                                    label: 'Recurring',
                                    onTap: () => Navigator.pushNamed(
                                        context, '/recurring_transactions'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Fixed slot: keeping the child count constant stops
                          // the stagger replaying when the budget loads in.
                          budgetProvider.hasOverallBudget
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 18),
                                  child: _budgetCard(
                                      context,
                                      txProvider.totalExpenses,
                                      budgetProvider.budget!.overall,
                                      currencySymbol),
                                )
                              : const SizedBox.shrink(),
                          Padding(
                            padding: const EdgeInsets.only(top: 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  child: SectionHeader(
                                    label: 'Recent activity',
                                    trailingText: 'See all',
                                    onTrailingTap: () => Navigator.pushNamed(
                                        context, '/transactions_history'),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                if (recent.isEmpty)
                                  EmptyState(
                                    icon: Symbols.add_rounded,
                                    title: 'No transactions yet.',
                                    subtitle:
                                        'Start tracking your first\nexpense or income.',
                                    actionLabel: 'Add transaction',
                                    onAction: () => Navigator.pushNamed(
                                        context, '/add_expense'),
                                  )
                                else
                                  for (var i = 0; i < recent.length; i++)
                                    TransactionTile(
                                      title: recent[i].title,
                                      subtitle: _rowSubtitle(
                                          recent[i].date, recent[i].category),
                                      amount: recent[i].amount,
                                      type: recent[i].type == 'income'
                                          ? MoneyType.income
                                          : MoneyType.expense,
                                      icon: getCategoryIconByName(
                                          recent[i].category, customCats),
                                      iconColor: getCategoryColor(
                                          recent[i].category, customCats),
                                      currencySymbol: currencySymbol,
                                      tags: recent[i].tags,
                                      showDivider: i != recent.length - 1,
                                      animationDelay:
                                          Duration(milliseconds: 70 * i),
                                      onTap: () => Navigator.pushNamed(
                                          context, '/edit_transaction',
                                          arguments: recent[i]),
                                    ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            const GlassBottomNav(currentIndex: 0),
          ],
        ),
      ),
    );
  }

  Widget _header(
    BuildContext context,
    AuthProvider auth,
    String firstName,
    String initials,
  ) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting,
                  style: AppTypography.bodyMedium
                      .copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  firstName.isEmpty ? 'there' : firstName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleLarge
                      .copyWith(fontSize: 26, color: colors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  DateFormat('EEEE, d MMMM').format(DateTime.now()),
                  style: AppTypography.bodySmall
                      .copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // The bell lists what needs attention right now; notification
          // *settings* live in the drawer.
          const NotificationsBell(),
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: 'Open menu',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // The avatar is the account menu: it opens the drawer, which
              // carries every screen plus a "View profile" row.
              onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: colors.pillGradient,
                  image: auth.userProfilePicUrl != null
                      ? DecorationImage(
                          image: NetworkImage(auth.userProfilePicUrl!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                alignment: Alignment.center,
                child: auth.userProfilePicUrl != null
                    ? null
                    : Text(
                        initials.isEmpty ? 'U' : initials,
                        style: AppTypography.titleMedium
                            .copyWith(color: Colors.white),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _budgetCard(
      BuildContext context, double spent, double limit, String symbol) {
    final colors = context.colors;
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
          const SizedBox(height: 4),
          Text(
            'Tap to adjust your limits',
            style:
                AppTypography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}
