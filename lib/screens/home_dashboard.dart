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
import '../widgets/money/category_icon.dart';
import '../widgets/money/transaction_tile.dart';
import '../widgets/progress/progress_bar_with_label.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/layout/section_header.dart';

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  @override
  void initState() {
    super.initState();
    // Fetch transactions when dashboard loads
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
    });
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

    return RootBackHandler(
      child: Scaffold(
        backgroundColor: colors.background,
        body: Stack(
          children: [
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(context, '/profile'),
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: colors.primaryContainer,
                            backgroundImage: authProvider.userProfilePicUrl != null
                                ? NetworkImage(authProvider.userProfilePicUrl!)
                                : null,
                            child: authProvider.userProfilePicUrl == null
                                ? Text(
                                    authProvider.userName.isNotEmpty ? authProvider.userName[0].toUpperCase() : 'U',
                                    style: AppTypography.titleMedium.copyWith(color: colors.primary),
                                  )
                                : null,
                          ),
                        ),
                        const Spacer(),
                        Text('Costly', style: AppTypography.titleLarge.copyWith(color: colors.textPrimary)),
                        const Spacer(),
                        IconButton(
                          onPressed: () => Navigator.pushNamed(context, '/notification_settings'),
                          icon: Icon(Icons.notifications_outlined, color: colors.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(onPressed: txProvider.goToPreviousMonth, icon: const Icon(Icons.chevron_left_rounded)),
                        Text(DateFormat('MMMM yyyy').format(txProvider.selectedMonth),
                            style: AppTypography.titleMedium.copyWith(color: colors.textPrimary)),
                        IconButton(
                          onPressed: txProvider.canGoToNextMonth ? txProvider.goToNextMonth : null,
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    BalanceHeroCard(
                      balance: txProvider.currentBalance,
                      income: txProvider.totalIncome,
                      expense: txProvider.totalExpenses,
                      currencySymbol: currencySymbol,
                      monthLabel: txProvider.isViewingCurrentMonth
                          ? 'Balance this month'
                          : 'Net for ${DateFormat('MMM yyyy').format(txProvider.selectedMonth)}',
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      children: [
                        Expanded(
                          child: StatCard(
                            icon: Icons.arrow_downward_rounded,
                            label: 'RECEIVED',
                            amount: txProvider.totalIncome,
                            type: MoneyType.income,
                            currencySymbol: currencySymbol,
                            onTap: () => Navigator.pushNamed(context, '/income_list'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: StatCard(
                            icon: Icons.arrow_upward_rounded,
                            label: 'EXPENSES',
                            amount: txProvider.totalExpenses,
                            type: MoneyType.expense,
                            currencySymbol: currencySymbol,
                            onTap: () => Navigator.pushNamed(context, '/expense_list'),
                          ),
                        ),
                      ],
                    ),
                    if (budgetProvider.hasOverallBudget) ...[
                      const SizedBox(height: AppSpacing.lg),
                      GestureDetector(
                        onTap: () => Navigator.pushNamed(context, '/budget_settings'),
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            boxShadow: AppShadows.card(Theme.of(context).brightness),
                          ),
                          child: ProgressBarWithLabel(
                            label: 'Monthly Budget',
                            spent: txProvider.totalExpenses,
                            limit: budgetProvider.budget!.overall,
                            currencySymbol: currencySymbol,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xxl),
                    Row(
                      children: [
                        Expanded(child: _quickAction(context, icon: Icons.remove_circle_outline, label: 'Add Expense', color: colors.expense, onTap: () => Navigator.pushNamed(context, '/add_expense'))),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: _quickAction(context, icon: Icons.add_circle_outline, label: 'Add Income', color: colors.income, onTap: () => Navigator.pushNamed(context, '/add_income'))),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: _quickAction(context, icon: Icons.pie_chart_outline, label: 'Budgets', color: colors.primary, onTap: () => Navigator.pushNamed(context, '/budget_settings'))),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: _quickAction(context, icon: Icons.savings_outlined, label: 'Goals', color: colors.accent, onTap: () => Navigator.pushNamed(context, '/savings_goals'))),
                      ],
                    ),
                    Builder(builder: (context) {
                      final usedCategories = <String>{for (final tx in txProvider.transactions) tx.category}.toList();
                      if (usedCategories.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xxl),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionHeader(label: 'Categories'),
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.lg,
                              runSpacing: AppSpacing.lg,
                              children: usedCategories.map((cat) {
                                final color = getCategoryColor(cat, customCats);
                                final icon = getCategoryIconByName(cat, customCats);
                                final count = txProvider.transactions.where((tx) => tx.category == cat).length;
                                return GestureDetector(
                                  onTap: () => Navigator.pushNamed(context, '/transactions_history', arguments: cat),
                                  child: Column(
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          CategoryIcon(icon: icon, color: color, size: 56),
                                          if (count > 0)
                                            Positioned(
                                              top: -4, right: -4,
                                              child: Container(
                                                padding: const EdgeInsets.all(4),
                                                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                                                decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: colors.surface, width: 2)),
                                                child: Center(child: Text('$count', style: AppTypography.labelSmall.copyWith(color: Colors.white, fontSize: 9))),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: AppSpacing.xs),
                                      Text(cat, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: AppSpacing.xxl),
                    SectionHeader(label: 'Recent Transactions', trailingText: 'See all', onTrailingTap: () => Navigator.pushNamed(context, '/transactions_history')),
                    const SizedBox(height: AppSpacing.md),
                    if (txProvider.recentTransactions.isEmpty)
                      const EmptyState(
                        icon: Icons.receipt_long,
                        title: 'No transactions yet',
                        subtitle: 'Add your first expense to get started',
                      )
                    else
                      ...txProvider.recentTransactions.map((tx) {
                        final isIncome = tx.type == 'income';
                        final catColor = getCategoryColor(tx.category, customCats);
                        final catIcon = getCategoryIconByName(tx.category, customCats);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: TransactionTile(
                            title: tx.title,
                            subtitle: '${tx.category} · ${DateFormat('MMM d').format(tx.date)}',
                            amount: tx.amount,
                            type: isIncome ? MoneyType.income : MoneyType.expense,
                            icon: catIcon,
                            iconColor: isIncome ? colors.primary : catColor,
                            currencySymbol: currencySymbol,
                            tags: tx.tags,
                            onTap: () => Navigator.pushNamed(context, '/edit_transaction', arguments: tx),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
            const FloatingNavBar(currentIndex: 0),
          ],
        ),
      ),
    );
  }

  Widget _quickAction(BuildContext context, {required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          boxShadow: AppShadows.card(Theme.of(context).brightness),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(label, textAlign: TextAlign.center, style: AppTypography.labelSmall.copyWith(color: colors.textSecondary, fontSize: 10)),
          ],
        ),
      ),
    );
  }
}
