// Dev-only visual harness (not shipped): renders shared widgets and a few
// screens in light + dark with real fonts, so the design can be reviewed without
// a Firebase login.
//   flutter build web --target tool/preview_main.dart --release --output build/preview
// then open index.html?page=home|history|login|download|kit|analytics|profile|debts|savings|budget|notifications (&h=1400 for a taller frame)  (&ts=1.3 for text scale).
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/debt_provider.dart';
import 'package:expense_tracker/providers/savings_goal_provider.dart';
import 'package:expense_tracker/providers/theme_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/analytics.dart';
import 'package:expense_tracker/screens/budget_settings.dart';
import 'package:expense_tracker/screens/debts_screen.dart';
import 'package:expense_tracker/screens/notification_settings_screen.dart';
import 'package:expense_tracker/screens/profile.dart';
import 'package:expense_tracker/screens/savings_goals_screen.dart';
import 'package:expense_tracker/screens/setup_screen.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/theme/app_typography.dart';
import 'package:expense_tracker/utils/transaction_grouping.dart';
import 'package:expense_tracker/widgets/feedback/app_button.dart';
import 'package:expense_tracker/widgets/feedback/empty_state.dart';
import 'package:expense_tracker/widgets/glass_bottom_nav.dart';
import 'package:expense_tracker/widgets/inputs/app_text_field.dart';
import 'package:expense_tracker/widgets/inputs/filter_chip_row.dart';
import 'package:expense_tracker/widgets/inputs/search_field.dart';
import 'package:expense_tracker/widgets/layout/app_card.dart';
import 'package:expense_tracker/widgets/layout/app_top_bar.dart';
import 'package:expense_tracker/widgets/layout/section_header.dart';
import 'package:expense_tracker/widgets/money/balance_hero_card.dart';
import 'package:expense_tracker/widgets/money/date_group_header.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:expense_tracker/widgets/money/transaction_tile.dart';
import 'package:expense_tracker/widgets/progress/app_progress_bar.dart';
import 'package:expense_tracker/widgets/progress/progress_bar_with_label.dart';
import 'package:expense_tracker/widgets/transactions/transaction_grouped_sliver.dart';
import 'package:expense_tracker/widgets/money/glass_stat_chip.dart';
import 'preview_fakes.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() => runApp(const _Preview());

class _Preview extends StatelessWidget {
  const _Preview();

  @override
  Widget build(BuildContext context) {
    final q = Uri.base.queryParameters;
    final ts = double.tryParse(q['ts'] ?? '') ?? 1.0;
    final page = q['page'] ?? 'home';
    final h = double.tryParse(q['h'] ?? '') ?? 844;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => MediaQuery(
        data:
            MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(ts)),
        child: child!,
      ),
      home: Scaffold(
        backgroundColor: const Color(0xFF888888),
        body: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Frame(theme: AppTheme.light, page: page, height: h),
            const SizedBox(width: 16),
            _Frame(theme: AppTheme.dark, page: page, height: h),
          ],
        ),
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.theme, required this.page, required this.height});
  final ThemeData theme;
  final String page;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: theme,
      child: Builder(builder: (context) {
        final c = context.colors;
        return SizedBox(
          width: 390,
          height: height,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(size: Size(390, height)),
            child: Material(
              color: c.background,
              child: MultiProvider(
                providers: [
                  ChangeNotifierProvider<ProfileProvider>(
                      create: (_) => FakeAuth()),
                  ChangeNotifierProvider<TransactionProvider>(
                      create: (_) => FakeTransactions()),
                  ChangeNotifierProvider<CategoryProvider>(
                      create: (_) => FakeCategories()),
                  ChangeNotifierProvider<BudgetProvider>(
                      create: (_) => FakeBudget()),
                  ChangeNotifierProvider<SavingsGoalProvider>(
                      create: (_) => FakeSavings()),
                  ChangeNotifierProvider<DebtProvider>(
                      create: (_) => FakeDebts()),
                  ChangeNotifierProvider<WalletProvider>(
                      create: (_) => WalletProvider()),
                  ChangeNotifierProvider<SmsInboxProvider>(
                      create: (_) => SmsInboxProvider(supported: false)),
                  ChangeNotifierProvider<ThemeProvider>(
                      create: (_) => ThemeProvider()),
                ],
                child: _page(page),
              ),
            ),
          ),
        );
      }),
    );
  }

  static Widget _page(String page) => switch (page) {
        'login' => const SetupScreen(),
        'analytics' => const AnalyticsScreen(),
        'profile' => const ProfileScreen(),
        'debts' => const DebtsScreen(),
        'savings' => const SavingsGoalsScreen(),
        'budget' => const BudgetSettingsScreen(),
        'notifications' => const NotificationSettingsScreen(),
        'history' => const _HistoryPage(),
        'kit' => const _KitPage(),
        _ => const _HomePage(),
      };
}

TransactionModel _tx(String id, String title, String cat, String type,
        double amt, DateTime d, {List<String> tags = const []}) =>
    TransactionModel(
        id: id,
        userId: 'u',
        title: title,
        amount: amt,
        type: type,
        category: cat,
        date: d,
        tags: tags);

class _HistoryPage extends StatelessWidget {
  const _HistoryPage();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = DateTime.now();
    DateTime at(int daysAgo, int h, int m) =>
        DateTime(now.year, now.month, now.day - daysAgo, h, m);
    final txs = [
      _tx('1', 'Groceries', 'Food', 'expense', 1850, at(0, 14, 15),
          tags: ['weekly']),
      _tx('2', 'Coffee', 'Food', 'expense', 420, at(0, 9, 5)),
      _tx('3', 'Salary', 'Salary', 'income', 18200, at(1, 9, 0)),
      _tx('4', 'Uber to office', 'Transport', 'expense', 640.5, at(2, 8, 30)),
      _tx('5', 'Netflix', 'Entertainment', 'expense', 1190, at(2, 20, 0),
          tags: ['subscription']),
      _tx('6', 'Electricity bill', 'Utilities', 'expense', 4300, at(3, 11, 45)),
    ];
    final totalIn =
        txs.where((t) => t.type == 'income').fold(0.0, (s, t) => s + t.amount);
    final totalOut =
        txs.where((t) => t.type == 'expense').fold(0.0, (s, t) => s + t.amount);
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppTopBar.large(
        title: 'History',
        actions: [
          TextButton(
            onPressed: () {},
            child: Text('Select',
                style: AppTypography.labelLarge.copyWith(color: c.primary)),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: CustomScrollView(
              slivers: [
                const SliverToBoxAdapter(child: SizedBox(height: 4)),
                SliverToBoxAdapter(
                    child: SearchField(
                        controller: TextEditingController(),
                        hint: 'Search title, category, notes')),
                SliverToBoxAdapter(
                  child: FilterChipRow(
                    labels: const ['All', 'Income', 'Expenses'],
                    selectedIndex: 0,
                    onSelected: (_) {},
                    trailing: [
                      FilterDropdownChip(label: 'Category', onTap: () {}),
                      FilterDropdownChip(label: 'Date range', onTap: () {}),
                    ],
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(spacing: 10, children: [
                      GlassStatChip(
                          icon: Symbols.arrow_upward_rounded,
                          label: 'Income',
                          amount: '+Rs ${totalIn.toStringAsFixed(0)}',
                          tone: context.colors.income),
                      GlassStatChip(
                          icon: Symbols.arrow_downward_rounded,
                          label: 'Expenses',
                          amount: '−Rs ${totalOut.toStringAsFixed(0)}',
                          tone: context.colors.expense),
                    ]),
                  ),
                ),
                ...transactionGroupSlivers(
                  groups: groupByDay(txs),
                  currencySymbol: 'Rs',
                  customCategories: const [],
                  selectedIds: const {},
                  selectionMode: false,
                  useRelativeDayLabels: true,
                  onTap: (_) {},
                  onLongPress: (_) {},
                  onSwipeDelete: (_) {},
                  onTagTap: (_) {},
                ),
                const SliverToBoxAdapter(
                    child: SizedBox(height: kGlassNavClearance)),
              ],
            ),
          ),
          GlassBottomNav(currentIndex: 1, onSelect: (_) {}),
        ],
      ),
    );
  }
}

class _KitPage extends StatelessWidget {
  const _KitPage();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        Text('Good evening',
            style: AppTypography.bodyMedium.copyWith(color: c.textSecondary)),
        Text('Sakitha',
            style: AppTypography.titleLarge.copyWith(color: c.textPrimary)),
        const SizedBox(height: 16),
        AuroraBalance(
          balance: 12450.75,
          series: const [9800, 10400, 11100, 10900, 11800, 12450.75],
          period: BalancePeriod.month,
          onPeriodChanged: (_) {},
          income: 82000,
          expenses: 31200,
          changePercent: 8.4,
          currencySymbol: 'Rs',
        ),
        const SizedBox(height: 20),
        const SectionHeader(label: 'Budget', trailingText: 'Edit'),
        const AppCard(
          child: Column(children: [
            ProgressBarWithLabel(
                label: 'Food & Dining',
                spent: 8200,
                limit: 10000,
                currencySymbol: 'Rs'),
            SizedBox(height: 14),
            ProgressBarWithLabel(
                label: 'Shopping',
                spent: 12000,
                limit: 10000,
                currencySymbol: 'Rs'),
          ]),
        ),
        const SizedBox(height: 20),
        const SectionHeader(label: 'Recent', trailingText: 'See all'),
        DateGroupHeader(date: DateTime.now(), net: -1250, currencySymbol: 'Rs'),
        const TransactionTile(
            title: 'Groceries',
            subtitle: 'Food · Today',
            amount: 1850,
            type: MoneyType.expense,
            icon: Symbols.shopping_basket_rounded,
            iconColor: Color(0xFFF99417),
            currencySymbol: 'Rs',
            tags: ['weekly']),
        const TransactionTile(
            title: 'Salary',
            subtitle: 'Income · Yesterday',
            amount: 18200,
            type: MoneyType.income,
            icon: Symbols.payments_rounded,
            iconColor: Color(0xFF14B8A6),
            currencySymbol: 'Rs'),
        const SizedBox(height: 16),
        FilterChipRow(
            labels: const ['All', 'Expenses', 'Income'],
            selectedIndex: 0,
            onSelected: (_) {}),
        const AppTextField(label: 'Title', hint: 'e.g. Lunch'),
        const SizedBox(height: 16),
        AppButton(label: 'Save transaction', onPressed: () {}),
        const SizedBox(height: 10),
        AppButton(
            label: 'Delete',
            variant: AppButtonVariant.destructive,
            onPressed: () {}),
        const EmptyState(
            icon: Symbols.receipt_long_rounded,
            title: 'No transactions yet',
            subtitle: 'Add your first expense to get started'),
      ],
    );
  }
}

/// Mirrors the real Home dashboard (header, hero, quick actions, budget, recent).
class _HomePage extends StatelessWidget {
  const _HomePage();

  Widget _quick(
      BuildContext context, IconData icon, String label, Color fg, Color bg) {
    final c = context.colors;
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: fg.withValues(alpha: 0.18)),
            ),
            child: Icon(icon, color: fg, size: 24),
          ),
          const SizedBox(height: 7),
          Text(label,
              style:
                  AppTypography.labelMedium.copyWith(color: c.textSecondary)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = DateTime.now();
    return Stack(
      fit: StackFit.expand,
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 30, 20, 120),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Good evening,',
                          style: AppTypography.labelMedium
                              .copyWith(color: c.textSecondary)),
                      Text('Sakitha',
                          style: AppTypography.titleLarge
                              .copyWith(color: c.textPrimary)),
                    ],
                  ),
                ),
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.surface,
                      border: Border.all(color: c.border)),
                  child: Icon(Symbols.notifications_rounded,
                      size: 22, color: c.textSecondary),
                ),
                const SizedBox(width: 10),
                CircleAvatar(
                  radius: 22,
                  backgroundColor: c.primaryContainer,
                  child: Text('SS',
                      style:
                          AppTypography.labelLarge.copyWith(color: c.primary)),
                ),
              ],
            ),
            const SizedBox(height: 18),
            AuroraBalance(
              balance: 12450.75,
              series: const [9800, 10400, 11100, 10900, 11800, 12450.75],
              period: BalancePeriod.month,
              onPeriodChanged: (_) {},
              income: 82000,
              expenses: 31200,
              changePercent: 8.4,
              currencySymbol: 'Rs',
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                _quick(context, Symbols.remove_rounded, 'Expense', c.expense,
                    c.expenseTint),
                _quick(context, Symbols.add_rounded, 'Income', c.income,
                    c.incomeTint),
                _quick(context, Symbols.donut_small_rounded, 'Budgets',
                    c.primary, c.primaryContainer),
                _quick(context, Symbols.savings_rounded, 'Goals', c.accentInk,
                    c.accentContainer),
              ],
            ),
            const SizedBox(height: 18),
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Monthly Budget',
                          style: AppTypography.labelLarge
                              .copyWith(color: c.textPrimary)),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                            color: c.warningTint,
                            borderRadius: BorderRadius.circular(999)),
                        child: Text('82% used',
                            style: AppTypography.labelMedium
                                .copyWith(color: c.warningInk)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text.rich(TextSpan(children: [
                    TextSpan(
                        text: 'Rs 24,500',
                        style: AppTypography.moneyStyle(MoneySize.title)
                            .copyWith(color: c.textPrimary)),
                    TextSpan(
                        text: ' / Rs 30,000',
                        style: AppTypography.labelMedium
                            .copyWith(color: c.textSecondary)),
                  ])),
                  const SizedBox(height: 10),
                  AppProgressBar(value: 0.82, color: c.warning, height: 8),
                  const SizedBox(height: 8),
                  Text('Rs 5,500 left · 9 days remaining',
                      style: AppTypography.bodySmall
                          .copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader(
                label: 'Recent transactions', trailingText: 'See all'),
            const TransactionTile(
                title: 'Groceries',
                subtitle: 'Food · 2:15 PM',
                amount: 1850,
                type: MoneyType.expense,
                icon: Symbols.shopping_basket_rounded,
                iconColor: Color(0xFFF99417),
                currencySymbol: 'Rs'),
            const TransactionTile(
                title: 'Salary',
                subtitle: 'Income · Yesterday',
                amount: 18200,
                type: MoneyType.income,
                icon: Symbols.payments_rounded,
                iconColor: Color(0xFF14B8A6),
                currencySymbol: 'Rs'),
            TransactionTile(
                title: 'Uber to office',
                subtitle: 'Transport · ${_d(now, 2)}',
                amount: 640.5,
                type: MoneyType.expense,
                icon: Symbols.directions_car_rounded,
                iconColor: const Color(0xFF3B82F6),
                currencySymbol: 'Rs'),
          ],
        ),
        GlassBottomNav(currentIndex: 0, onSelect: (_) {}),
      ],
    );
  }

  static String _d(DateTime now, int back) {
    final d = now.subtract(Duration(days: back));
    const w = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${w[d.weekday - 1]}, ${d.day} ${m[d.month - 1]}';
  }
}
