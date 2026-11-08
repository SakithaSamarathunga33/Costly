import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import '../widgets/feedback/tappable.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/profile_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../widgets/app_animations.dart';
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

enum _Tab { expenses, income, trends }

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  _Tab _tab = _Tab.expenses;
  String? _expandedCategory;

  /// Donut centre: the total (false) or the top category's share (true).
  bool _percent = false;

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

  /// Arrow, signed percentage and "from last month". Green when the number
  /// moved the good way, red when it moved the bad way; the arrow and sign
  /// carry the direction without colour.
  Widget? _trendChip(BuildContext context, double now, double before,
      {required bool upIsGood}) {
    if (before <= 0) return null;
    final colors = context.colors;
    final pct = (now - before) / before * 100;
    final up = pct >= 0;
    final tone = up == upIsGood ? colors.income : colors.expense;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 2,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(up ? Symbols.north_east_rounded : Symbols.south_east_rounded,
              size: 16, color: tone),
          const SizedBox(width: 4),
          Text(
            '${up ? '+' : '−'}${pct.abs().toStringAsFixed(1)}%',
            style: AppTypography.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: tone,
                fontFeatures: AppTypography.tabular),
          ),
        ]),
        Text('from last month',
            style:
                AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tx = Provider.of<TransactionProvider>(context);
    final auth = Provider.of<ProfileProvider>(context);
    final customCats = Provider.of<CategoryProvider>(context).customCategories;
    final budget = Provider.of<BudgetProvider>(context);
    final symbol = auth.currencySymbol;
    String money(double v) =>
        AppMoneyFormat.currency(symbol, v, decimalDigits: 0);

    final hasRange = tx.hasCustomRange;
    final rangeLabel = hasRange
        ? '${DateFormat('d MMM').format(tx.customDateRange!.start)} – ${DateFormat('d MMM').format(tx.customDateRange!.end)}'
        : DateFormat('MMMM yyyy').format(tx.selectedMonth);
    final prev = DateTime(tx.selectedMonth.year, tx.selectedMonth.month - 1, 1);

    final (headline, sub) = switch (_tab) {
      _Tab.expenses => (
          'Your spending',
          hasRange ? 'this range' : 'this month'
        ),
      _Tab.income => ('Your income', hasRange ? 'this range' : 'this month'),
      _Tab.trends => ('Category', 'trends'),
    };
    final note = _tab == _Tab.trends ? '6-month history per category' : null;

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AmbientOrb(top: 180, left: -5, diameter: 400, opacity: 0.5),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, 10, AppSpacing.gutter, kGlassNavClearance),
              children: staggered([
                // Date pill sits right of the headline; the title shrinks to
                // keep "Your spending" on one line rather than wrap.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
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
                                        style: TextStyle(
                                            color: colors.textSecondary)),
                                  ],
                                ),
                              )),
                          if (note != null) ...[
                            const SizedBox(height: 4),
                            Text(note,
                                style: AppTypography.bodyMedium
                                    .copyWith(color: colors.textSecondary)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Flexible: at 2x text the pill ellipsizes its label
                    // instead of overflowing the row.
                    Flexible(
                        flex: 2, child: _rangePill(tx, rangeLabel, hasRange)),
                  ],
                ),
                const SizedBox(height: 18),
                SegmentedToggle<_Tab>(
                  height: 52,
                  filled: true,
                  options: const [
                    SegmentOption(_Tab.expenses, 'Expenses',
                        icon: Symbols.pie_chart_rounded),
                    SegmentOption(_Tab.income, 'Income',
                        icon: Symbols.trending_up_rounded),
                    SegmentOption(_Tab.trends, 'Trends',
                        icon: Symbols.bar_chart_rounded),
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
                      _Tab.trends => _trendsTab(context, tx, customCats, money),
                    },
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rangePill(TransactionProvider tx, String label, bool hasRange) {
    final colors = context.colors;
    return Tappable(
      label: 'Date range: $label',
      radius: AppRadius.full,
      onTap: () => _pickDateRange(tx),
      customActions: {
        if (hasRange)
          const CustomSemanticsAction(label: 'Clear date range'):
              tx.clearCustomDateRange,
      },
      child: Container(
        padding: const EdgeInsets.only(left: 12, right: 8),
        height: 44,
        decoration: BoxDecoration(
          color: colors.isDark ? colors.surfaceVariant : colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: colors.border),
          boxShadow: AppShadows.card(colors),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Symbols.calendar_today_rounded,
                size: 18, color: colors.textSecondary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelMedium
                      .copyWith(color: colors.textPrimary)),
            ),
            const SizedBox(width: 4),
            hasRange
                ? Tappable(
                    label: 'Clear date range',
                    minSize: 32,
                    radius: AppRadius.full,
                    onTap: tx.clearCustomDateRange,
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(Symbols.close_rounded,
                          size: 16, color: colors.lavender),
                    ),
                  )
                : Icon(Symbols.keyboard_arrow_down_rounded,
                    size: 16, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }

  // Sentence case for screen readers; the small-caps look is display only.
  Widget _caption(BuildContext context, String text) => Semantics(
        header: true,
        label: text,
        excludeSemantics: true,
        child: Text(
          text.toUpperCase(),
          style: AppTypography.labelSmall.copyWith(
              letterSpacing: 1.2, color: context.colors.textSecondary),
        ),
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
        title: 'No expense data',
        subtitle: 'Add an expense to see where\nyour money goes.',
      );
    }
    final trend = hasRange
        ? null
        : _trendChip(context, total, tx.totalForMonth(prev, 'expense'),
            upIsGood: false);
    final top = sorted.isEmpty ? null : sorted.first;
    final topShare =
        top == null || total <= 0 ? 0 : (top.value / total * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _caption(context, 'Total expenses'),
                        const SizedBox(height: 8),
                        FinancialAmount(
                          amount: total,
                          currency: Provider.of<ProfileProvider>(context,
                                  listen: false)
                              .currencySymbol,
                          size: FinancialAmountSize.hero,
                          showDecimals: false,
                          color: colors.expense,
                          mutedColor: colors.expense,
                        ),
                        if (trend != null) ...[
                          const SizedBox(height: 8),
                          trend
                        ],
                      ],
                    ),
                  ),
                  if (sorted.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 168,
                      child: SegmentedToggle<bool>(
                        height: 38,
                        options: const [
                          SegmentOption(false, 'Amount'),
                          SegmentOption(true, 'Percentage'),
                        ],
                        value: _percent,
                        onChanged: (v) => setState(() => _percent = v),
                      ),
                    ),
                  ],
                ],
              ),
              if (sorted.isNotEmpty) ...[
                const SizedBox(height: 22),
                SizedBox(
                  height: 236,
                  child: Stack(
                    children: [
                      Center(
                        child: AppDonutChart(
                          slices: [
                            for (var i = 0; i < sorted.length; i++)
                              DonutSlice(sorted[i].key, sorted[i].value,
                                  getCategoryColor(sorted[i].key, customCats)),
                          ],
                          centerTitle: _percent ? '$topShare%' : money(total),
                          centerCaption: _percent ? top!.key : 'Total spent',
                        ),
                      ),
                      // Callout for the biggest slice, as in the design.
                      Positioned(
                        right: 0,
                        top: 18,
                        child: ExcludeSemantics(
                          child: _calloutChip(context, top!.key, topShare,
                              getCategoryColor(top.key, customCats)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (sorted.isNotEmpty) ...[
          const SizedBox(height: 14),
          for (final e in sorted)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _categoryCard(context, e.key, e.value, counts[e.key] ?? 0,
                  total, budget, customCats, money, tx),
            ),
        ],
        const SizedBox(height: 10),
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
      ],
    );
  }

  Widget _calloutChip(
      BuildContext context, String name, int share, Color stored) {
    final colors = context.colors;
    final tone = colors.categoryTone(stored);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      decoration: BoxDecoration(
        color: colors.isDark ? colors.surfaceVariant : colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: tone, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 90),
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(color: tone)),
            ),
            Text('$share%',
                style: AppTypography.labelLarge
                    .copyWith(color: colors.textPrimary)),
          ],
        ),
      ]),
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

  /// One category: icon, name, amount, share and a bar in its tone. Tapping
  /// opens it in place: count, budget use and the three biggest entries.
  Widget _categoryCard(
    BuildContext context,
    String name,
    double amount,
    int n,
    double total,
    BudgetProvider budget,
    List<Map<String, dynamic>> customCats,
    String Function(double) money,
    TransactionProvider tx, {
    String type = 'expense',
  }) {
    final colors = context.colors;
    final stored = getCategoryColor(name, customCats);
    final tone = colors.categoryTone(stored);
    final open = _expandedCategory == name;
    final share = total <= 0 ? 0.0 : amount / total;
    // Budgets are spending limits; income sources have none.
    final limit = type == 'expense' ? budget.categoryLimit(name) : 0.0;
    final top = open
        ? (tx.filteredTransactions
            .where((t) => t.type == type && t.category == name)
            .toList()
          ..sort((a, b) => b.amount.compareTo(a.amount)))
        : const <TransactionModel>[];
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      onTap: () => setState(() => _expandedCategory = open ? null : name),
      borderColor:
          open ? Color.lerp(colors.border, colors.primary, 0.55) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryIcon(
                  icon: getCategoryIconByName(name, customCats),
                  color: stored,
                  size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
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
                      const SizedBox(width: 12),
                      Text('${(share * 100).round()}%',
                          style: AppTypography.moneyStyle(MoneySize.body)
                              .copyWith(
                                  fontSize: 14, color: colors.textPrimary)),
                    ]),
                    const SizedBox(height: 8),
                    AppProgressBar(value: share, color: tone, height: 6),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              AnimatedRotation(
                turns: open ? 0.25 : 0,
                duration: AppMotion.of(context, AppMotion.fast),
                child: Icon(Symbols.chevron_right_rounded,
                    size: 20, color: colors.textSecondary),
              ),
            ],
          ),
          if (open) ...[
            const SizedBox(height: 12),
            Text(
              '$n transaction${n == 1 ? '' : 's'}'
              '${limit > 0 ? ' · ${(amount / limit * 100).round()}% of its ${money(limit)} limit' : ''}',
              style:
                  AppTypography.bodySmall.copyWith(color: colors.textSecondary),
            ),
            if (limit > 0) ...[
              const SizedBox(height: 8),
              AppProgressBar(
                  value: amount / limit,
                  color: budgetColor(colors, amount / limit),
                  height: 6),
            ],
            const SizedBox(height: 10),
            for (final t in top.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 8, right: 8),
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
        title: 'No income data',
        subtitle: 'Record income to see where\nit comes from.',
      );
    }
    final trend = hasRange
        ? null
        : _trendChip(context, income, tx.totalForMonth(prev, 'income'),
            upIsGood: true);

    final counts = <String, int>{};
    for (final t in tx.filteredTransactions.where((t) => t.type == 'income')) {
      counts[t.category] = (counts[t.category] ?? 0) + 1;
    }
    final top = sources.isEmpty ? null : sources.first;
    final topShare =
        top == null || income <= 0 ? 0 : (top.value / income * 100).round();
    final budget = Provider.of<BudgetProvider>(context, listen: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          radius: 26,
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _caption(context, 'Total income'),
              const SizedBox(height: 8),
              FinancialAmount(
                amount: income,
                currency: Provider.of<ProfileProvider>(context, listen: false)
                    .currencySymbol,
                size: FinancialAmountSize.hero,
                showDecimals: false,
                color: colors.income,
                mutedColor: colors.income,
              ),
              if (trend != null) ...[const SizedBox(height: 8), trend],
              if (sources.isNotEmpty) ...[
                const SizedBox(height: 22),
                SizedBox(
                  height: 236,
                  child: Stack(
                    children: [
                      Center(
                        child: AppDonutChart(
                          slices: [
                            for (final s in sources)
                              DonutSlice(s.key, s.value,
                                  getCategoryColor(s.key, customCats)),
                          ],
                          centerTitle: money(income),
                          centerCaption: 'Total income',
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 18,
                        child: ExcludeSemantics(
                          child: _calloutChip(context, top!.key, topShare,
                              getCategoryColor(top.key, customCats)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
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
                        color: net >= 0 ? colors.income : colors.textPrimary),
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
                                          colors.expense)),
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
                  _legend(context, colors.expense, 'Expenses'),
                ],
              ),
            ],
          ),
        ),
        if (sources.isNotEmpty) ...[
          const SizedBox(height: 22),
          _caption(context, 'Income by source'),
          const SizedBox(height: 12),
          for (final e in sources)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _categoryCard(context, e.key, e.value, counts[e.key] ?? 0,
                  income, budget, customCats, money, tx,
                  type: 'income'),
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
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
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
        title: 'No spending data yet',
        subtitle: 'Category history appears once\nyou add expenses.',
      );
    }
    // 1 column on a phone, 2 on a tablet, 3 on desktop.
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1024 ? 3 : (width >= 600 ? 2 : 1);

    final cards = [
      for (final e in trends)
        _trendCard(context, e.key, e.value, customCats, money,
            tx.rollingSixMonthLabels),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Category spending trends',
            style:
                AppTypography.titleMedium.copyWith(color: colors.textPrimary)),
        const SizedBox(height: 4),
        Text('Compare your spending over the last 6 months',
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

  /// Icon, name, this month's figure and its change against the six-month
  /// average on the left; six bars in the category's tone on the right.
  /// Tapping opens the category on the Expenses tab.
  Widget _trendCard(
    BuildContext context,
    String name,
    List<double> series,
    List<Map<String, dynamic>> customCats,
    String Function(double) money,
    List<String> labels,
  ) {
    final colors = context.colors;
    final stored = getCategoryColor(name, customCats);
    final color = colors.categoryTone(stored);
    final now = series.last;
    final avg = series.reduce((a, b) => a + b) / series.length;
    final pct = avg > 0 ? ((now - avg) / avg * 100).round() : null;
    final up = (pct ?? 0) > 0;
    final tone = up ? colors.expense : colors.income;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      onTap: () => setState(() {
        _tab = _Tab.expenses;
        _expandedCategory = name;
      }),
      child: Row(
        children: [
          CategoryIcon(
              icon: getCategoryIconByName(name, customCats),
              color: stored,
              size: 44),
          const SizedBox(width: 12),
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelLarge
                        .copyWith(color: colors.textPrimary)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(money(now),
                      style: AppTypography.moneyStyle(MoneySize.headline)
                          .copyWith(fontSize: 20, color: colors.textPrimary)),
                ),
                if (pct != null) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: tone.withValues(
                              alpha: colors.isDark ? 0.18 : 0.10),
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        child: Text(
                          '${up ? '▲ +' : '▼ −'}${pct.abs()}%',
                          style: AppTypography.bodySmall.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: tone,
                              fontFeatures: AppTypography.tabular),
                        ),
                      ),
                      Text('vs 6-month avg',
                          style: AppTypography.bodySmall.copyWith(
                              fontSize: 12, color: colors.textSecondary)),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: SizedBox(
              height: 78,
              child: MonthBars(
                values: series,
                labels: labels,
                color: color,
                gap: 5,
                ramp: true,
                gradientHighlight: false,
              ),
            ),
          ),
          Icon(Symbols.chevron_right_rounded,
              size: 20, color: colors.textSecondary),
        ],
      ),
    );
  }
}
