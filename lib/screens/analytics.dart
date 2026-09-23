import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../widgets/app_animations.dart';
import '../widgets/app_menu_drawer.dart';
import '../widgets/charts/donut_chart.dart';
import '../widgets/charts/month_bars.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/layout/ambient_orb.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/money/financial_amount.dart';
import '../widgets/money/money_text.dart';
import '../widgets/progress/app_progress_bar.dart';
import '../widgets/root_back_handler.dart';

enum _Tab { expenses, income, trends }

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  _Tab _tab = _Tab.expenses;
  String? _expandedCategory;

  Future<void> _pickDateRange(TransactionProvider txProvider) async {
    final initial = txProvider.customDateRange ??
        DateTimeRange(
          start: txProvider.selectedMonth,
          end: DateTime(txProvider.selectedMonth.year,
              txProvider.selectedMonth.month + 1, 0),
        );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: initial,
    );
    if (picked != null) txProvider.setCustomDateRange(picked);
  }

  /// Chip carrying an arrow, the percentage and what it is compared against.
  /// Green only ever means "the number moved the good way".
  Widget? _trendChip(BuildContext context, double now, double before,
      {required bool upIsGood}) {
    if (before <= 0) return null;
    final colors = context.colors;
    final pct = (now - before) / before * 100;
    final up = pct >= 0;
    final good = up == upIsGood;
    final tone = good ? colors.income : colors.textPrimary;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: good
                ? colors.income.withValues(alpha: 0.14)
                : colors.surfaceVariant,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                  up
                      ? Symbols.trending_up_rounded
                      : Symbols.trending_down_rounded,
                  size: 14,
                  color: tone),
              const SizedBox(width: 4),
              Text(
                '${pct.abs().toStringAsFixed(1)}%',
                style: AppTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: tone,
                    fontFeatures: AppTypography.tabular),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text('compared with last month',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall
                  .copyWith(color: colors.textSecondary)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tx = Provider.of<TransactionProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final customCats = Provider.of<CategoryProvider>(context).customCategories;
    final budget = Provider.of<BudgetProvider>(context);
    final symbol = auth.currencySymbol;
    String money(double v) =>
        AppMoneyFormat.currency(symbol, v, decimalDigits: 0);

    final hasRange = tx.hasCustomRange;
    final rangeLabel = hasRange
        ? '${DateFormat('d MMM').format(tx.customDateRange!.start)} – ${DateFormat('d MMM').format(tx.customDateRange!.end)}'
        : DateFormat('MMMM').format(tx.selectedMonth);
    final prev =
        DateTime(tx.selectedMonth.year, tx.selectedMonth.month - 1, 1);

    final (headline, sub) = switch (_tab) {
      _Tab.expenses => ('Your spending', hasRange ? 'this range' : 'this month'),
      _Tab.income => ('Your income', hasRange ? 'this range' : 'this month'),
      _Tab.trends => ('Category', 'trends'),
    };

    return RootBackHandler(
      child: Scaffold(
        backgroundColor: colors.background,
        endDrawer: const AppMenuDrawer(),
        body: Stack(
          fit: StackFit.expand,
          children: [
            const AmbientOrb(top: 180, left: -5, diameter: 400, opacity: 0.5),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.gutter, 10,
                    AppSpacing.gutter, kGlassNavClearance),
                children: staggered([
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            style: AppTypography.screenTitle.copyWith(
                                fontSize: 30,
                                height: 1.08,
                                color: colors.textPrimary),
                            children: [
                              TextSpan(text: '$headline\n'),
                              TextSpan(
                                  text: sub,
                                  style:
                                      TextStyle(color: colors.textSecondary)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _rangePill(tx, rangeLabel, hasRange),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SegmentedToggle<_Tab>(
                    options: const [
                      SegmentOption(_Tab.expenses, 'Expenses'),
                      SegmentOption(_Tab.income, 'Income'),
                      SegmentOption(_Tab.trends, 'Trends'),
                    ],
                    value: _tab,
                    onChanged: (t) => setState(() => _tab = t),
                  ),
                  const SizedBox(height: 18),
                  // Tab bodies cross-fade and shift 8px instead of sliding.
                  AnimatedSwitcher(
                    duration: AppMotion.of(context, AppMotion.smooth),
                    switchInCurve: AppMotion.standard,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                                begin: const Offset(0.02, 0), end: Offset.zero)
                            .animate(anim),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_tab),
                      child: switch (_tab) {
                        _Tab.expenses => _expensesTab(context, tx, budget,
                            customCats, money, prev, hasRange),
                        _Tab.income => _incomeTab(
                            context, tx, customCats, money, prev, hasRange),
                        _Tab.trends =>
                          _trendsTab(context, tx, customCats, money),
                      },
                    ),
                  ),
                ]),
              ),
            ),
            const GlassBottomNav(currentIndex: 2),
          ],
        ),
      ),
    );
  }

  Widget _rangePill(TransactionProvider tx, String label, bool hasRange) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: 'Date range: $label',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pickDateRange(tx),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.only(left: 14, right: 8),
              height: 38,
              decoration: BoxDecoration(
                color: colors.surfaceVariant,
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label,
                      style: AppTypography.labelMedium
                          .copyWith(color: colors.textPrimary)),
                  const SizedBox(width: 4),
                  hasRange
                      ? Semantics(
                          button: true,
                          label: 'Clear date range',
                          excludeSemantics: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: tx.clearCustomDateRange,
                            child: Icon(Symbols.close_rounded,
                                size: 16, color: colors.lavender),
                          ),
                        )
                      : Icon(Symbols.keyboard_arrow_down_rounded,
                          size: 16, color: colors.textSecondary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _caption(BuildContext context, String text) => Text(
        text.toUpperCase(),
        style: AppTypography.labelSmall
            .copyWith(letterSpacing: 1.2, color: context.colors.textSecondary),
      );

  // ── Expenses ────────────────────────────────────────────────────────────

  Widget _expensesTab(
    BuildContext context,
    TransactionProvider tx,
    BudgetProvider budget,
    List<Map<String, dynamic>> customCats,
    String Function(double) money,
    DateTime prev,
    bool hasRange,
  ) {
    final colors = context.colors;
    final total = tx.filteredTotalExpenses;
    final byCat = tx.filteredExpensesByCategory;
    final sorted = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final counts = <String, int>{};
    for (final t in tx.filteredTransactions.where((t) => t.type == 'expense')) {
      counts[t.category] = (counts[t.category] ?? 0) + 1;
    }
    if (sorted.isEmpty &&
        total == 0 &&
        tx.rollingSixMonthExpenseTotals.every((v) => v == 0)) {
      return const EmptyState(
        icon: Symbols.pie_chart_rounded,
        title: 'No expense data.',
        subtitle: 'Add an expense to see where\nyour money goes.',
      );
    }
    final trend = hasRange
        ? null
        : _trendChip(context, total, tx.totalForMonth(prev, 'expense'),
            upIsGood: false);
    final expanded = _expandedCategory ??
        (sorted.isNotEmpty ? sorted.first.key : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FinancialAmount(
          amount: total,
          currency:
              Provider.of<AuthProvider>(context, listen: false).currencySymbol,
          size: FinancialAmountSize.hero,
          showDecimals: false,
          mutedColor: colors.textSecondary,
        ),
        if (trend != null) ...[const SizedBox(height: 10), trend],
        if (sorted.isNotEmpty) ...[
          const SizedBox(height: 26),
          Center(
            child: AppDonutChart(
              slices: [
                for (var i = 0; i < sorted.length; i++)
                  DonutSlice(sorted[i].key, sorted[i].value,
                      getCategoryColor(sorted[i].key, customCats)),
              ],
              centerTitle: money(total),
              centerCaption: 'Total spent',
            ),
          ),
          const SizedBox(height: 20),
          for (final e in sorted)
            ChartLegendRow(
              label: e.key,
              amount: money(e.value),
              percent: total <= 0 ? 0 : e.value / total,
              color: getCategoryColor(e.key, customCats),
            ),
        ],
        const SizedBox(height: 20),
        AppCard(
          radius: 26,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Spending trend',
                      style: AppTypography.labelLarge
                          .copyWith(color: colors.textPrimary)),
                  Text('Last 6 months',
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary)),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 170,
                child: MonthBars(
                  values: tx.rollingSixMonthExpenseTotals,
                  labels: tx.rollingSixMonthLabels,
                  color: colors.primary,
                  gap: 10,
                  large: true,
                  averageLabel:
                      'Avg ${AppMoneyFormat.compact(_average(tx.rollingSixMonthExpenseTotals))}',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                      'Highest · ${_highestLabel(tx.rollingSixMonthExpenseTotals, tx.rollingSixMonthLabels)}',
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary)),
                  Text(
                    money(_highest(tx.rollingSixMonthExpenseTotals)),
                    style: AppTypography.moneyStyle(MoneySize.body)
                        .copyWith(fontSize: 13, color: colors.textPrimary),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (sorted.isNotEmpty) ...[
          const SizedBox(height: 22),
          _caption(context, 'By category'),
          const SizedBox(height: 12),
          for (final e in sorted)
            e.key == expanded
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _expandedCategoryCard(context, e.key, e.value,
                        counts[e.key] ?? 0, total, budget, customCats, money, tx),
                  )
                : _compactCategoryRow(context, e.key, e.value, total,
                    customCats, money),
        ],
      ],
    );
  }

  static double _average(List<double> v) =>
      v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;

  static double _highest(List<double> v) =>
      v.isEmpty ? 0 : v.reduce((a, b) => a > b ? a : b);

  static String _highestLabel(List<double> v, List<String> labels) {
    if (v.isEmpty) return '—';
    var best = 0;
    for (var i = 1; i < v.length; i++) {
      if (v[i] > v[best]) best = i;
    }
    return labels[best];
  }

  /// The focused category: icon, count, share bar against its budget (or its
  /// share of total when there is no limit), and its biggest entries.
  Widget _expandedCategoryCard(
    BuildContext context,
    String name,
    double amount,
    int n,
    double total,
    BudgetProvider budget,
    List<Map<String, dynamic>> customCats,
    String Function(double) money,
    TransactionProvider tx,
  ) {
    final colors = context.colors;
    final limit = budget.categoryLimit(name);
    final hasLimit = limit > 0;
    final ratio =
        hasLimit ? amount / limit : (total <= 0 ? 0.0 : amount / total);
    final top = tx.filteredTransactions
        .where((t) => t.type == 'expense' && t.category == name)
        .toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    return AppCard(
      borderColor: Color.lerp(colors.border, colors.primary, 0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryIcon(
                  icon: getCategoryIconByName(name, customCats),
                  color: getCategoryColor(name, customCats),
                  size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLarge
                            .copyWith(color: colors.textPrimary)),
                    const SizedBox(height: 2),
                    Text('$n transaction${n == 1 ? '' : 's'}',
                        style: AppTypography.bodySmall.copyWith(
                            fontSize: 12, color: colors.textSecondary)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(money(amount),
                      style: AppTypography.moneyStyle(MoneySize.body)
                          .copyWith(color: colors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(
                    hasLimit
                        ? '${(ratio * 100).round()}% of limit'
                        : '${(ratio * 100).round()}% of spending',
                    style: AppTypography.bodySmall
                        .copyWith(fontSize: 12, color: colors.textSecondary),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          AppProgressBar(
            value: ratio,
            color: hasLimit ? budgetColor(colors, ratio) : colors.primary,
            gradient: hasLimit && ratio >= 0.8 ? null : colors.pillGradient,
            height: 6,
          ),
          if (top.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final t in top.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyMedium
                              .copyWith(color: colors.textSecondary)),
                    ),
                    Text(money(t.amount),
                        style: AppTypography.moneyStyle(MoneySize.body)
                            .copyWith(
                                fontWeight: FontWeight.w500,
                                color: colors.textPrimary)),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _compactCategoryRow(
    BuildContext context,
    String name,
    double amount,
    double total,
    List<Map<String, dynamic>> customCats,
    String Function(double) money,
  ) {
    final colors = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: () => setState(() => _expandedCategory = name),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors
                      .categoryTone(getCategoryColor(name, customCats))),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLarge
                      .copyWith(color: colors.textPrimary)),
            ),
            Text(money(amount),
                style: AppTypography.bodyMedium
                    .copyWith(color: colors.textSecondary)),
            const SizedBox(width: 10),
            Text('${total <= 0 ? 0 : (amount / total * 100).round()}%',
                style: AppTypography.moneyStyle(MoneySize.body)
                    .copyWith(fontSize: 14, color: colors.textPrimary)),
            const SizedBox(width: 6),
            Icon(Symbols.chevron_right_rounded,
                size: 16, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }

  // ── Income ──────────────────────────────────────────────────────────────

  Widget _incomeTab(
    BuildContext context,
    TransactionProvider tx,
    List<Map<String, dynamic>> customCats,
    String Function(double) money,
    DateTime prev,
    bool hasRange,
  ) {
    final colors = context.colors;
    final income = tx.filteredTotalIncome;
    final expense = tx.filteredTotalExpenses;
    final net = income - expense;
    final sources = tx.filteredIncomeByCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final inc6 = tx.rollingSixMonthIncomeTotals;
    final exp6 = tx.rollingSixMonthExpenseTotals;
    final max6 = [...inc6, ...exp6].fold<double>(0, (m, v) => v > m ? v : m);
    if (income == 0 && sources.isEmpty && inc6.every((v) => v == 0)) {
      return const EmptyState(
        icon: Symbols.savings_rounded,
        title: 'No income data.',
        subtitle: 'Record income to see where\nit comes from.',
      );
    }
    final trend = hasRange
        ? null
        : _trendChip(context, income, tx.totalForMonth(prev, 'income'),
            upIsGood: true);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FinancialAmount(
          amount: income,
          currency:
              Provider.of<AuthProvider>(context, listen: false).currencySymbol,
          size: FinancialAmountSize.hero,
          showDecimals: false,
          mutedColor: colors.textSecondary,
        ),
        if (trend != null) ...[const SizedBox(height: 10), trend],
        const SizedBox(height: 22),
        AppCard(
          radius: 26,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Income vs expenses',
                      style: AppTypography.labelLarge
                          .copyWith(color: colors.textPrimary)),
                  Text(
                    'Net ${net >= 0 ? '+' : '−'} ${money(net.abs())}',
                    style: AppTypography.moneyStyle(MoneySize.body).copyWith(
                        fontSize: 13,
                        color:
                            net >= 0 ? colors.income : colors.textPrimary),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 130,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < inc6.length; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            SizedBox(
                              height: 100,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(
                                      child: _bar(context, inc6[i], max6,
                                          colors.income)),
                                  const SizedBox(width: 4),
                                  Expanded(
                                      child: _bar(context, exp6[i], max6,
                                          colors.primary)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              tx.rollingSixMonthLabels[i],
                              style: AppTypography.bodySmall.copyWith(
                                  fontSize: 12, color: colors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _legend(context, colors.income, 'Income'),
                  const SizedBox(width: 16),
                  _legend(context, colors.primary, 'Expenses'),
                ],
              ),
            ],
          ),
        ),
        if (sources.isNotEmpty) ...[
          const SizedBox(height: 22),
          _caption(context, 'Income by source'),
          const SizedBox(height: 16),
          Center(
            child: AppDonutChart(
              size: 200,
              strokeWidth: 20,
              slices: [
                for (final s in sources)
                  DonutSlice(
                      s.key, s.value, getCategoryColor(s.key, customCats)),
              ],
              centerTitle: money(income),
              centerCaption: 'Total income',
            ),
          ),
          const SizedBox(height: 18),
          for (final s in sources)
            ChartLegendRow(
              label: s.key,
              amount: money(s.value),
              percent: income <= 0 ? 0 : s.value / income,
              color: getCategoryColor(s.key, customCats),
            ),
        ],
      ],
    );
  }

  Widget _bar(BuildContext context, double v, double max, Color color) => Align(
        alignment: Alignment.bottomCenter,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(
              begin: 4, end: max <= 0 ? 4 : (v / max * 100).clamp(4.0, 100.0)),
          duration: AppMotion.of(context, AppMotion.premium),
          curve: AppMotion.standard,
          builder: (context, h, _) => Container(
            height: h,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
      );

  Widget _legend(BuildContext context, Color color, String label) => Row(
        children: [
          Container(
              width: 10,
              height: 10,
              decoration:
                  BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(label,
              style: AppTypography.bodySmall
                  .copyWith(color: context.colors.textSecondary)),
        ],
      );

  // ── Trends ──────────────────────────────────────────────────────────────

  Widget _trendsTab(
    BuildContext context,
    TransactionProvider tx,
    List<Map<String, dynamic>> customCats,
    String Function(double) money,
  ) {
    final colors = context.colors;
    final trends = tx.categoryTrends.entries.toList()
      ..sort((a, b) => b.value.last.compareTo(a.value.last));
    if (trends.isEmpty) {
      return const EmptyState(
        icon: Symbols.show_chart_rounded,
        title: 'No spending data yet.',
        subtitle: 'Category history appears once\nyou add expenses.',
      );
    }
    // 1 column on a phone, 2 on a tablet, 3 on desktop.
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1024 ? 3 : (width >= 600 ? 2 : 1);

    final cards = [
      for (final e in trends)
        _trendCard(context, e.key, e.value, customCats, money),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Category spending trends',
            style:
                AppTypography.titleMedium.copyWith(color: colors.textPrimary)),
        const SizedBox(height: 4),
        Text('6-month history per category',
            style:
                AppTypography.bodySmall.copyWith(color: colors.textSecondary)),
        const SizedBox(height: 16),
        if (columns == 1)
          for (final c in cards)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: c)
        else
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final c in cards)
                SizedBox(
                  width: (width - AppSpacing.gutter * 2 - 12 * (columns - 1)) /
                      columns,
                  child: c,
                ),
            ],
          ),
      ],
    );
  }

  Widget _trendCard(
    BuildContext context,
    String name,
    List<double> series,
    List<Map<String, dynamic>> customCats,
    String Function(double) money,
  ) {
    final colors = context.colors;
    final color = colors.categoryTone(getCategoryColor(name, customCats));
    final now = series.last;
    final before = series.length > 1 ? series[series.length - 2] : 0.0;
    final pct = before > 0 ? ((now - before) / before * 100).round() : null;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryIcon(
                  icon: getCategoryIconByName(name, customCats),
                  color: color,
                  size: 36),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLarge
                            .copyWith(color: colors.textPrimary)),
                    const SizedBox(height: 2),
                    Text(money(now),
                        style: AppTypography.moneyStyle(MoneySize.body)
                            .copyWith(color: colors.textSecondary)),
                  ],
                ),
              ),
              if (pct != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                        pct >= 0
                            ? Symbols.trending_up_rounded
                            : Symbols.trending_down_rounded,
                        size: 14,
                        color: pct > 0 ? colors.textPrimary : colors.income),
                    const SizedBox(width: 4),
                    Text(
                      '${pct.abs()}%',
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: FontWeight.w600,
                        color: pct > 0 ? colors.textPrimary : colors.income,
                        fontFeatures: AppTypography.tabular,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 48,
            child: MonthBars(
              values: series,
              labels: List.filled(series.length, ''),
              color: color,
              gap: 6,
              showLabels: false,
              gradientHighlight: false,
            ),
          ),
        ],
      ),
    );
  }
}
