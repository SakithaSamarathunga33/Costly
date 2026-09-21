import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/category_provider.dart';
import '../utils/constants.dart';
import '../widgets/floating_nav_bar.dart';
import '../widgets/root_back_handler.dart';
import '../providers/budget_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/savings_goal_provider.dart';
import '../providers/debt_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/money/balance_hero_card.dart';
import '../widgets/money/stat_card.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/transaction_tile.dart';
import '../widgets/progress/app_progress_bar.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/skeleton_loader.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/section_header.dart';

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enterCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );

  late final Animation<double> _enterFade =
      CurvedAnimation(parent: _enterCtrl, curve: Curves.easeOut);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      if (authProvider.isLoggedIn) {
        Provider.of<TransactionProvider>(context, listen: false)
            .fetchTransactions(authProvider.userId);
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
      _enterCtrl.forward();
    });
  }

  @override
  void dispose() {
    _enterCtrl.dispose();
    super.dispose();
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning,';
    if (h < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  /// "+12% vs last month" style trend; null when there is no previous month to compare.
  String? _trend(double now, double before) {
    if (before <= 0) return null;
    final pct = ((now - before) / before * 100).round();
    return '${pct >= 0 ? '+' : '−'}${pct.abs()}% vs last month';
  }

  String _rowSubtitle(DateTime date, String category) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    final recent = day == today || day == today.subtract(const Duration(days: 1));
    return '$category · ${DateFormat(recent ? 'h:mm a' : 'EEE, d MMM').format(date)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final authProvider = Provider.of<AuthProvider>(context);
    final currencySymbol = authProvider.currencySymbol;
    final txProvider = Provider.of<TransactionProvider>(context);
    final budgetProvider = Provider.of<BudgetProvider>(context);
    final catProvider = Provider.of<CategoryProvider>(context);
    final customCats = catProvider.customCategories;
    final month = txProvider.selectedMonth;
    final prevMonth = DateTime(month.year, month.month - 1, 1);
    final firstName = authProvider.userName.trim().split(RegExp(r'\s+')).first;
    final initials = authProvider.userName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final booting = txProvider.isLoading && txProvider.transactions.isEmpty;

    return RootBackHandler(
      child: Scaffold(
        backgroundColor: colors.background,
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: booting
                  ? const HomeSkeleton()
                  : FadeTransition(
                      opacity: _enterFade,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                            AppSpacing.xl, 6, AppSpacing.xl, kFloatingNavBarClearance),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ── Header gradient wash ──────────────────────
                            Container(
                              padding: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    colors.primary.withValues(alpha: 0.05),
                                    Colors.transparent,
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _greeting,
                                          style: AppTypography.labelMedium.copyWith(
                                            fontWeight: FontWeight.w500,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          firstName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.titleLarge.copyWith(
                                            fontSize: 20,
                                            letterSpacing: -0.4,
                                            color: colors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  GestureDetector(
                                    onTap: () => Navigator.pushNamed(
                                        context, '/notification_settings'),
                                    child: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: colors.surface,
                                        border: Border.all(color: colors.border),
                                        boxShadow: AppShadows.card(
                                            Theme.of(context).brightness),
                                      ),
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          Icon(Icons.notifications_rounded,
                                              size: 22, color: colors.textSecondary),
                                          Positioned(
                                            top: 10,
                                            right: 11,
                                            child: Container(
                                              width: 9,
                                              height: 9,
                                              decoration: BoxDecoration(
                                                color: colors.accent,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                    color: colors.surface, width: 2),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  GestureDetector(
                                    onTap: () =>
                                        Navigator.pushNamed(context, '/profile'),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        boxShadow: AppShadows.card(
                                            Theme.of(context).brightness),
                                      ),
                                      child: CircleAvatar(
                                        radius: 22,
                                        backgroundColor: colors.primaryContainer,
                                        backgroundImage:
                                            authProvider.userProfilePicUrl != null
                                                ? NetworkImage(
                                                    authProvider.userProfilePicUrl!)
                                                : null,
                                        child:
                                            authProvider.userProfilePicUrl == null
                                                ? Text(
                                                    initials.isEmpty ? 'U' : initials,
                                                    style: AppTypography.labelLarge
                                                        .copyWith(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: colors.primary),
                                                  )
                                                : null,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            BalanceHeroCard(
                              balance: txProvider.currentBalance,
                              income: txProvider.totalIncome,
                              expense: txProvider.totalExpenses,
                              currencySymbol: currencySymbol,
                              title: txProvider.isViewingCurrentMonth
                                  ? 'Balance this month'
                                  : 'Net balance',
                              monthLabel: DateFormat('MMM yyyy').format(month),
                              onPrevMonth: txProvider.goToPreviousMonth,
                              onNextMonth: txProvider.canGoToNextMonth
                                  ? txProvider.goToNextMonth
                                  : null,
                              onIncomeTap: () =>
                                  Navigator.pushNamed(context, '/income_list'),
                              onExpenseTap: () =>
                                  Navigator.pushNamed(context, '/expense_list'),
                            ),
                            const SizedBox(height: 18),
                            // ── Quick Actions ─────────────────────────────
                            Row(
                              children: [
                                Expanded(
                                  child: _quickAction(context,
                                      icon: Icons.remove_rounded,
                                      label: 'Expense',
                                      fg: colors.expense,
                                      bg: colors.expenseTint,
                                      route: '/add_expense'),
                                ),
                                Expanded(
                                  child: _quickAction(context,
                                      icon: Icons.add_rounded,
                                      label: 'Income',
                                      fg: colors.income,
                                      bg: colors.incomeTint,
                                      route: '/add_income'),
                                ),
                                Expanded(
                                  child: _quickAction(context,
                                      icon: Icons.donut_small_rounded,
                                      label: 'Budgets',
                                      fg: colors.primary,
                                      bg: colors.primaryContainer,
                                      route: '/budget_settings'),
                                ),
                                Expanded(
                                  child: _quickAction(context,
                                      icon: Icons.savings_rounded,
                                      label: 'Goals',
                                      fg: colors.accentInk,
                                      bg: colors.accentContainer,
                                      route: '/savings_goals'),
                                ),
                              ],
                            ),
                            if (budgetProvider.hasOverallBudget) ...[
                              const SizedBox(height: 18),
                              _budgetCard(context, txProvider.totalExpenses,
                                  budgetProvider.budget!.overall, currencySymbol),
                            ],
                            const SizedBox(height: 18),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: StatCard(
                                    icon: Icons.trending_up_rounded,
                                    label: 'Income',
                                    amount: txProvider.totalIncome,
                                    type: MoneyType.income,
                                    currencySymbol: currencySymbol,
                                    trendText: _trend(txProvider.totalIncome,
                                        txProvider.totalForMonth(prevMonth, 'income')),
                                    trendColor: colors.income,
                                    onTap: () =>
                                        Navigator.pushNamed(context, '/income_list'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: StatCard(
                                    icon: Icons.trending_down_rounded,
                                    label: 'Expenses',
                                    amount: txProvider.totalExpenses,
                                    type: MoneyType.expense,
                                    currencySymbol: currencySymbol,
                                    trendText: _trend(txProvider.totalExpenses,
                                        txProvider.totalForMonth(prevMonth, 'expense')),
                                    onTap: () =>
                                        Navigator.pushNamed(context, '/expense_list'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            SectionHeader(
                              label: 'Recent transactions',
                              trailingText: 'See all',
                              onTrailingTap: () => Navigator.pushNamed(
                                  context, '/transactions_history'),
                            ),
                            const SizedBox(height: 8),
                            if (txProvider.recentTransactions.isEmpty)
                              const EmptyState(
                                icon: Icons.receipt_long_rounded,
                                title: 'No transactions yet',
                                subtitle: 'Add your first expense to get started',
                              )
                            else
                              ...txProvider.recentTransactions
                                  .asMap()
                                  .entries
                                  .map((entry) {
                                final i = entry.key;
                                final tx = entry.value;
                                final isIncome = tx.type == 'income';
                                return TransactionTile(
                                  title: tx.title,
                                  subtitle: _rowSubtitle(tx.date, tx.category),
                                  amount: tx.amount,
                                  type: isIncome
                                      ? MoneyType.income
                                      : MoneyType.expense,
                                  icon: getCategoryIconByName(
                                      tx.category, customCats),
                                  iconColor: getCategoryColor(
                                      tx.category, customCats),
                                  currencySymbol: currencySymbol,
                                  animationDelay:
                                      Duration(milliseconds: 60 * i),
                                  onTap: () => Navigator.pushNamed(
                                      context, '/edit_transaction',
                                      arguments: tx),
                                );
                              }),
                          ],
                        ),
                      ),
                    ),
            ),
            const FloatingNavBar(currentIndex: 0),
          ],
        ),
      ),
    );
  }

  Widget _budgetCard(
      BuildContext context, double spent, double limit, String symbol) {
    final colors = context.colors;
    final ratio = limit <= 0 ? 0.0 : spent / limit;
    final over = spent > limit;
    final color = budgetColor(colors, ratio);
    final now = DateTime.now();
    final daysLeft = DateTime(now.year, now.month + 1, 0).day - now.day;
    final left = AppMoneyFormat.currency(symbol, (limit - spent).abs());
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => Navigator.pushNamed(context, '/budget_settings'),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left colour bar
              Container(width: 4, color: color.withValues(alpha: 0.8)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Monthly Budget',
                            style: AppTypography.labelLarge
                                .copyWith(color: colors.textPrimary),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: ratio >= 1
                                  ? colors.dangerTint
                                  : ratio >= 0.8
                                      ? colors.warningTint
                                      : colors.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              over
                                  ? 'Over budget'
                                  : '${(ratio * 100).round()}% used',
                              style: AppTypography.labelMedium.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: ratio >= 1
                                    ? colors.danger
                                    : (ratio >= 0.8
                                        ? colors.warningInk
                                        : colors.primary),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: AppMoneyFormat.currency(symbol, spent),
                              style: AppTypography.moneyStyle(MoneySize.title)
                                  .copyWith(color: colors.textPrimary),
                            ),
                            TextSpan(
                              text:
                                  ' / ${AppMoneyFormat.currency(symbol, limit)}',
                              style: AppTypography.labelMedium.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: colors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      AppProgressBar(value: ratio, color: color, height: 8),
                      const SizedBox(height: 8),
                      Text(
                        over
                            ? 'Over by $left'
                            : '$left left · $daysLeft days remaining',
                        style: AppTypography.labelMedium.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quickAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color fg,
    required Color bg,
    required String route,
  }) {
    return _AnimatedQuickAction(
      icon: icon,
      label: label,
      fg: fg,
      bg: bg,
      onTap: () => Navigator.pushNamed(context, route),
    );
  }
}

/// Quick action button with press-scale animation.
class _AnimatedQuickAction extends StatefulWidget {
  const _AnimatedQuickAction({
    required this.icon,
    required this.label,
    required this.fg,
    required this.bg,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color fg;
  final Color bg;
  final VoidCallback onTap;

  @override
  State<_AnimatedQuickAction> createState() => _AnimatedQuickActionState();
}

class _AnimatedQuickActionState extends State<_AnimatedQuickAction>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
    lowerBound: 0.90,
    upperBound: 1.0,
    value: 1.0,
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _down(_) => _ctrl.reverse();
  void _up(_) => _ctrl.forward();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: _down,
      onTapUp: _up,
      onTapCancel: () => _ctrl.forward(),
      child: ScaleTransition(
        scale: _ctrl,
        child: Column(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: widget.bg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: widget.fg.withValues(alpha: 0.18),
                  width: 1,
                ),
              ),
              child: Icon(widget.icon, color: widget.fg, size: 24),
            ),
            const SizedBox(height: 7),
            Text(
              widget.label,
              style: AppTypography.labelSmall.copyWith(
                fontSize: 11,
                letterSpacing: 0,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
