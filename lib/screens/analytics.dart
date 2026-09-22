import 'package:flutter/material.dart';
import '../widgets/app_menu_drawer.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../widgets/charts/month_bars.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/app_animations.dart';
import '../widgets/floating_nav_bar.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/section_header.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/money/money_text.dart';
import '../widgets/progress/app_progress_bar.dart';
import '../widgets/root_back_handler.dart';
import 'package:material_symbols_icons/symbols.dart';

enum _Tab { expenses, income, trends }

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  _Tab _tab = _Tab.expenses;

  Future<void> _pickDateRange(TransactionProvider txProvider) async {
    final initial = txProvider.customDateRange ??
        DateTimeRange(
          start: txProvider.selectedMonth,
          end: DateTime(txProvider.selectedMonth.year, txProvider.selectedMonth.month + 1, 0),
        );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: initial,
    );
    if (picked != null) txProvider.setCustomDateRange(picked);
  }

  /// "↓ 4% vs last month" line; null when there is no prior month to compare.
  Widget? _delta(BuildContext context, double now, double before, {required bool upIsGood}) {
    if (before <= 0) return null;
    final colors = context.colors;
    final pct = ((now - before) / before * 100).round();
    final up = pct >= 0;
    final good = up == upIsGood;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        '${up ? '↑' : '↓'} ${pct.abs()}% vs last month',
        style: AppTypography.labelMedium.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: good ? colors.income : colors.expense,
        ),
      ),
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
    String money(double v) => AppMoneyFormat.currency(symbol, v);

    final hasRange = tx.hasCustomRange;
    final rangeLabel = hasRange
        ? '${DateFormat('MMM d').format(tx.customDateRange!.start)} – ${DateFormat('MMM d').format(tx.customDateRange!.end)}'
        : (tx.isViewingCurrentMonth ? 'This month' : DateFormat('MMM yyyy').format(tx.selectedMonth));
    final prev = DateTime(tx.selectedMonth.year, tx.selectedMonth.month - 1, 1);

    return RootBackHandler(
      child: Scaffold(
        backgroundColor: colors.background,
        endDrawer: const AppMenuDrawer(),
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 10, AppSpacing.xl, kFloatingNavBarClearance),
                children: staggered([
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Text(
                          'Analytics',
                          style: AppTypography.titleLarge.copyWith(fontSize: 26, letterSpacing: -0.6, color: colors.textPrimary),
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: 'Date range: $rangeLabel',
                        child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _pickDateRange(tx),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Center(
                            widthFactor: 1,
                            child: Container(
                          padding: const EdgeInsets.fromLTRB(13, 4, 4, 4),
                          decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(999)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                rangeLabel,
                                style: AppTypography.labelMedium.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: colors.primary),
                              ),
                              const SizedBox(width: 2),
                              hasRange
                                  ? Semantics(
                                      button: true,
                                      label: 'Clear date range',
                                      excludeSemantics: true,
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: tx.clearCustomDateRange,
                                        child: SizedBox(
                                          width: 40,
                                          height: 40,
                                          child: Icon(Symbols.close_rounded, size: 18, color: colors.primary),
                                        ),
                                      ),
                                    )
                                  : Padding(
                                      padding: const EdgeInsets.only(right: 4),
                                      child: Icon(Symbols.arrow_drop_down_rounded, size: 20, color: colors.primary),
                                    ),
                            ],
                          ),
                        ),
                          ),
                        ),
                      ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SegmentedToggle<_Tab>(
                    options: const [
                      SegmentOption(_Tab.expenses, 'Expenses'),
                      SegmentOption(_Tab.income, 'Income'),
                      SegmentOption(_Tab.trends, 'Trends'),
                    ],
                    value: _tab,
                    onChanged: (t) => setState(() => _tab = t),
                  ),
                  const SizedBox(height: 16),
                  // Tab bodies cross-fade and lift instead of hard-swapping.
                  AnimatedSwitcher(
                    duration: noMotion(context) ? Duration.zero : const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(anim),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_tab),
                      child: switch (_tab) {
                        _Tab.expenses => _expensesTab(context, tx, budget, customCats, money, prev, hasRange),
                        _Tab.income => _incomeTab(context, tx, customCats, money, prev, hasRange),
                        _Tab.trends => _trendsTab(context, tx, customCats, money),
                      },
                    ),
                  ),
                ]),
              ),
            ),
            const FloatingNavBar(currentIndex: 2),
          ],
        ),
      ),
    );
  }

  Widget _caption(BuildContext context, String text) =>
      Text(text.toUpperCase(), style: AppTypography.labelSmall.copyWith(color: context.colors.textSecondary));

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
    final sorted = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final counts = <String, int>{};
    for (final t in tx.filteredTransactions.where((t) => t.type == 'expense')) {
      counts[t.category] = (counts[t.category] ?? 0) + 1;
    }
    if (sorted.isEmpty && total == 0 && tx.rollingSixMonthExpenseTotals.every((v) => v == 0)) {
      return const EmptyState(
        icon: Symbols.insert_chart_rounded,
        title: 'No expenses yet',
        subtitle: 'Add expenses to see where your money goes',
      );
    }
    final delta = hasRange ? null : _delta(context, total, tx.totalForMonth(prev, 'expense'), upIsGood: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _caption(context, 'Total expenses'),
                const SizedBox(height: 8),
                Text(money(total), style: AppTypography.moneyStyle(MoneySize.headline).copyWith(color: colors.textPrimary)),
                if (delta != null) delta,
                const SizedBox(height: 18),
                SizedBox(
                  height: 128,
                  child: MonthBars(
                    values: tx.rollingSixMonthExpenseTotals,
                    labels: tx.rollingSixMonthLabels,
                    color: colors.primary,
                    showValues: true,
                    gap: 8,
                    large: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (sorted.isNotEmpty) ...[
          AppCard(
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('By category', style: AppTypography.labelLarge.copyWith(color: colors.textPrimary)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      SizedBox(
                        width: 132,
                        height: 132,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            PieChart(
                              PieChartData(
                                sectionsSpace: 0,
                                centerSpaceRadius: 46,
                                startDegreeOffset: -90,
                                sections: [
                                  for (final e in sorted)
                                    PieChartSectionData(
                                      value: e.value,
                                      color: getCategoryColor(e.key, customCats),
                                      radius: 20,
                                      showTitle: false,
                                    ),
                                ],
                              ),
                            ),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('TOTAL',
                                    style: AppTypography.labelSmall.copyWith(fontSize: 12, color: colors.textSecondary)),
                                const SizedBox(height: 2),
                                Text(
                                  NumberFormat('#,##0').format(total),
                                  style: AppTypography.labelLarge.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          children: [
                            for (final e in sorted.take(5))
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4.5),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 9,
                                      height: 9,
                                      decoration: BoxDecoration(
                                        color: getCategoryColor(e.key, customCats),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        e.key,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.labelMedium.copyWith(fontSize: 12, color: colors.textPrimary),
                                      ),
                                    ),
                                    Text(
                                      '${(e.value / total * 100).round()}%',
                                      style: AppTypography.labelSmall.copyWith(
                                        fontSize: 12,
                                        letterSpacing: 0,
                                        color: colors.textSecondary,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const SectionHeader(label: 'Top categories'),
          const SizedBox(height: 10),
          // One card, hairline dividers: reads as a single list instead of a stack of boxes.
          AppCard(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (var i = 0; i < sorted.length; i++) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: colors.border),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: _topCategoryRow(context, sorted[i].key, sorted[i].value, counts[sorted[i].key] ?? 0, total, budget, customCats, money),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _topCategoryRow(
    BuildContext context,
    String name,
    double amount,
    int n,
    double total,
    BudgetProvider budget,
    List<Map<String, dynamic>> customCats,
    String Function(double) money,
  ) {
    final colors = context.colors;
    final limit = budget.categoryLimit(name);
    final hasLimit = limit > 0;
    final ratio = hasLimit ? amount / limit : (total <= 0 ? 0.0 : amount / total);
    return SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CategoryIcon(icon: getCategoryIconByName(name, customCats), color: getCategoryColor(name, customCats)),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: AppTypography.labelMedium.copyWith(fontSize: 14, color: colors.textPrimary)),
                      const SizedBox(height: 1),
                      Text('$n transaction${n == 1 ? '' : 's'}',
                          style: AppTypography.bodySmall.copyWith(fontSize: 12, color: colors.textSecondary)),
                    ],
                  ),
                ),
                Text(money(amount), style: AppTypography.moneyStyle(MoneySize.body).copyWith(color: colors.textPrimary)),
              ],
            ),
            const SizedBox(height: 10),
            AppProgressBar(value: ratio, color: hasLimit ? budgetColor(colors, ratio) : colors.primary, height: 6),
            const SizedBox(height: 10),
            Text(
              hasLimit ? '${(ratio * 100).round()}% of limit' : '${(ratio * 100).round()}% of total spending',
              style: AppTypography.labelMedium.copyWith(fontSize: 12, color: colors.textSecondary),
            ),
          ],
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
    final sources = tx.filteredIncomeByCategory.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final inc6 = tx.rollingSixMonthIncomeTotals;
    final exp6 = tx.rollingSixMonthExpenseTotals;
    final max6 = [...inc6, ...exp6].fold<double>(0, (m, v) => v > m ? v : m);
    final delta = hasRange ? null : _delta(context, income, tx.totalForMonth(prev, 'income'), upIsGood: true);

    return Column(
      children: [
        AppCard(
          child: SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _caption(context, 'Total income'),
                const SizedBox(height: 8),
                Text(money(income), style: AppTypography.moneyStyle(MoneySize.headline).copyWith(color: colors.income)),
                if (delta != null) delta,
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Income vs expenses', style: AppTypography.labelLarge.copyWith(color: colors.textPrimary)),
                  Text(
                    'Net ${net >= 0 ? '+' : '−'}${money(net.abs())}',
                    style: AppTypography.labelMedium.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: net >= 0 ? colors.income : colors.expense,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 116,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 6; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            SizedBox(
                              height: 92,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Expanded(child: _bar(inc6[i], max6, colors.income)),
                                  const SizedBox(width: 3),
                                  Expanded(child: _bar(exp6[i], max6, colors.expense)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              tx.rollingSixMonthLabels[i],
                              style: AppTypography.labelSmall.copyWith(fontSize: 12, letterSpacing: 0, color: colors.textSecondary),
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
                  _legend(context, colors.expense, 'Expenses'),
                ],
              ),
            ],
          ),
        ),
        if (sources.isNotEmpty) ...[
          const SizedBox(height: 16),
          AppCard(
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Income by source', style: AppTypography.labelLarge.copyWith(color: colors.textPrimary)),
                  const SizedBox(height: 12),
                  for (final s in sources)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: getCategoryColor(s.key, customCats),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(s.key,
                                style: AppTypography.labelMedium.copyWith(color: colors.textPrimary)),
                          ),
                          Text(money(s.value),
                              style: AppTypography.labelMedium.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              )),
                          SizedBox(
                            width: 40,
                            child: Text(
                              '${income <= 0 ? 0 : (s.value / income * 100).round()}%',
                              textAlign: TextAlign.right,
                              style: AppTypography.labelSmall.copyWith(fontSize: 12, letterSpacing: 0, color: colors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _bar(double v, double max, Color color) => Align(
        alignment: Alignment.bottomCenter,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          height: max <= 0 ? 4 : (v / max * 90).clamp(4.0, 90.0),
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(5), bottom: Radius.circular(2)),
          ),
        ),
      );

  Widget _legend(BuildContext context, Color color, String label) => Row(
        children: [
          Container(width: 9, height: 9, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(label, style: AppTypography.labelSmall.copyWith(fontSize: 12, letterSpacing: 0, fontWeight: FontWeight.w600, color: context.colors.textSecondary)),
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
        title: 'No trends yet',
        subtitle: 'Category history appears once you add expenses',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Category spending trends',
            style: AppTypography.titleLarge.copyWith(fontSize: 17, color: colors.textPrimary)),
        const SizedBox(height: 2),
        Text('6-month history per category',
            style: AppTypography.bodyMedium.copyWith(fontSize: 13, color: colors.textSecondary)),
        const SizedBox(height: 12),
        for (final e in trends)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Builder(builder: (context) {
              final color = getCategoryColor(e.key, customCats);
              final now = e.value.last;
              final before = e.value.length > 1 ? e.value[e.value.length - 2] : 0.0;
              final pct = before > 0 ? ((now - before) / before * 100).round() : null;
              return AppCard(
                radius: 20,
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CategoryIcon(icon: getCategoryIconByName(e.key, customCats), color: color),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.key, style: AppTypography.labelMedium.copyWith(fontSize: 14, color: colors.textPrimary)),
                                Text(money(now),
                                    style: AppTypography.moneyStyle(MoneySize.body).copyWith(fontSize: 16, color: colors.textPrimary)),
                              ],
                            ),
                          ),
                          if (pct != null)
                            Text(
                              '${pct >= 0 ? '+' : '−'}${pct.abs()}% vs last month',
                              style: AppTypography.labelMedium.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: pct > 0 ? colors.expense : colors.income,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 44,
                        child: MonthBars(
                          values: e.value,
                          labels: List.filled(e.value.length, ''),
                          color: color,
                          gap: 5,
                          showLabels: false,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
      ],
    );
  }
}
