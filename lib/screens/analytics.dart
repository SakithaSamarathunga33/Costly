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
import '../widgets/charts/sparkline.dart';
import '../widgets/charts/month_bars.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/aurora_backdrop.dart';
import '../widgets/layout/section_header.dart';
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
    final period = hasRange ? 'in this range' : 'this month';
    final subtitle = switch (_tab) {
      _Tab.expenses => 'Your spending $period',
      _Tab.income => 'Your income $period',
      _Tab.trends => '6-month history per category',
    };

    return Scaffold(
      backgroundColor: colors.background,
      body: ListView(
        padding: const EdgeInsets.only(bottom: kGlassNavClearance),
        children: [
          AuroraHero(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.gutter, 6, AppSpacing.gutter, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text('Analytics',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.screenTitle
                            .copyWith(color: colors.textPrimary)),
                  ),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    // 75% ink, not textSecondary: AA on the aurora.
                    style: AppTypography.bodyMedium.copyWith(
                        color: colors.textPrimary.withValues(alpha: 0.75)),
                  ),
                  const SizedBox(height: 16),
                  _rangePill(tx, rangeLabel, hasRange),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: staggered([
                SegmentedToggle<_Tab>(
                  height: 46,
                  filled: true,
                  options: const [
                    SegmentOption(_Tab.expenses, 'Expenses'),
                    SegmentOption(_Tab.income, 'Income'),
                    SegmentOption(_Tab.trends, 'Trends'),
                  ],
                  value: _tab,
                  onChanged: (t) => setState(() => _tab = t),
                ),
                const SizedBox(height: 20),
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

  /// Frosted pill on the aurora: the month, or the custom range with a clear
  /// button. Natural width, left-aligned under the title.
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
        constraints: const BoxConstraints(minHeight: 44),
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: colors.isDark ? 0.32 : 0.6),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
              color: colors.isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Symbols.calendar_month_rounded,
                size: 20, color: colors.lavender),
            const SizedBox(width: 8),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelLarge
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
                          size: 16, color: colors.textPrimary),
                    ),
                  )
                : Icon(Symbols.expand_more_rounded,
                    size: 18, color: colors.textPrimary),
          ],
        ),
      ),
    );
  }

  /// The tab's total straight on the sheet, signed and in its money colour,
  /// with what it is and the change from last month under it.
  Widget _figure(BuildContext context, double amount, String caption,
      {required bool income, Widget? trend}) {
    final colors = context.colors;
    final tone = income ? colors.income : colors.expense;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FinancialAmount(
          amount: amount,
          currency: context.read<ProfileProvider>().currencySymbol,
          size: FinancialAmountSize.hero,
          showDecimals: false,
          sign: amount > 0 ? (income ? '+' : '−') : null,
          color: tone,
          mutedColor: tone,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(caption,
                style: AppTypography.bodyMedium
                    .copyWith(color: colors.textSecondary)),
            if (trend != null) trend,
          ],
        ),
      ],
    );
  }

  /// "This month", the month being viewed, or the custom range: what the
  /// totals on this screen cover.
  String _period(TransactionProvider tx, bool hasRange) => hasRange
      ? 'In this range'
      : tx.isViewingCurrentMonth
          ? 'This month'
          : DateFormat('MMMM yyyy').format(tx.selectedMonth);

  /// The board's soft area chart of the last six months, straight on the
  /// sheet, with the month under each point.
  Widget _trendArea(BuildContext context, List<double> values,
      List<String> labels, String what, String Function(double) money) {
    final colors = context.colors;
    return Column(
      children: [
        Sparkline(
          height: 96,
          strokeWidth: 2.5,
          values: values.length >= 2 ? values : [0, 0],
          lineGradient: [colors.primary, colors.lavender],
          fillColor:
              colors.lavender.withValues(alpha: colors.isDark ? 0.2 : 0.26),
          semanticLabel: '$what over the last six months: '
              '${[
            for (var i = 0; i < values.length; i++)
              '${labels[i]} ${money(values[i])}'
          ].join(', ')}',
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final l in labels)
                Expanded(
                  child: Text(l,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// A smaller donut with a legend of the biggest slices beside it (stacked
  /// when there is no room: a narrow phone or large text).
  Widget _donutWithLegend(
    BuildContext context,
    List<MapEntry<String, double>> sorted,
    List<Map<String, dynamic>> customCats,
    String Function(double) money, {
    required String centerTitle,
    required String centerCaption,
  }) {
    final colors = context.colors;
    final donut = AppDonutChart(
      size: 150,
      strokeWidth: 18,
      slices: [
        for (final e in sorted)
          DonutSlice(e.key, e.value, getCategoryColor(e.key, customCats)),
      ],
      centerTitle: centerTitle,
      centerCaption: centerCaption,
    );
    final legend = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final e in sorted.take(5))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                      color: colors
                          .categoryTone(getCategoryColor(e.key, customCats)),
                      shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(e.key,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyMedium
                          .copyWith(color: colors.textPrimary)),
                ),
                const SizedBox(width: 8),
                Text(money(e.value),
                    style: AppTypography.moneyStyle(MoneySize.body)
                        .copyWith(fontSize: 14, color: colors.textPrimary)),
              ],
            ),
          ),
      ],
    );
    return LayoutBuilder(builder: (context, box) {
      final roomy = box.maxWidth >= 330 &&
          MediaQuery.textScalerOf(context).scale(1) <= 1.3;
      if (!roomy) {
        return Column(children: [donut, const SizedBox(height: 16), legend]);
      }
      return Row(
        children: [
          donut,
          const SizedBox(width: 20),
          Expanded(child: legend),
        ],
      );
    });
  }

  /// Related rows in one card with hairline dividers between them.
  Widget _group(BuildContext context, List<Widget> rows) {
    final colors = context.colors;
    return AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: colors.border),
              rows[i],
            ],
          ],
        ),
      ),
    );
  }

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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _figure(context, total, _period(tx, hasRange),
            income: false, trend: trend),
        const SizedBox(height: 20),
        _trendArea(context, tx.rollingSixMonthExpenseTotals,
            tx.rollingSixMonthLabels, 'Spending', money),
        if (sorted.isNotEmpty) ...[
          const SizedBox(height: 22),
          SegmentedToggle<bool>(
            height: 44,
            filled: true,
            options: const [
              SegmentOption(false, 'Amount'),
              SegmentOption(true, 'Percentage'),
            ],
            value: _percent,
            onChanged: (v) => setState(() => _percent = v),
          ),
          const SizedBox(height: 18),
          _donutWithLegend(context, sorted, customCats, money,
              centerTitle: _percent ? '$topShare%' : money(total),
              centerCaption: _percent ? top!.key : 'Total spent'),
          const SizedBox(height: 20),
          _group(context, [
            for (final e in sorted)
              _categoryRow(context, e.key, e.value, counts[e.key] ?? 0, total,
                  budget, customCats, money, tx),
          ]),
        ],
      ],
    );
  }

  /// One category row of a [_group]: icon, name, amount, share and a bar in
  /// its tone. Tapping opens it in place: count, budget use and the three biggest entries.
  Widget _categoryRow(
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
    return Semantics(
      expanded: open,
      child: InkWell(
        onTap: () => setState(() => _expandedCategory = open ? null : name),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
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
                        // The board's row: the name over its bar, the
                        // figure on the right (the share in Percentage mode).
                        Row(children: [
                          Expanded(
                            child: Text(name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelLarge
                                    .copyWith(color: colors.textPrimary)),
                          ),
                          const SizedBox(width: 8),
                          Text(
                              _percent
                                  ? '${(share * 100).round()}%'
                                  : money(amount),
                              style: AppTypography.moneyStyle(MoneySize.body)
                                  .copyWith(
                                      fontSize: 15, color: colors.textPrimary)),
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
                  style: AppTypography.bodySmall
                      .copyWith(color: colors.textSecondary),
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
    final budget = Provider.of<BudgetProvider>(context, listen: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _figure(context, income, _period(tx, hasRange),
            income: true, trend: trend),
        const SizedBox(height: 20),
        _trendArea(context, inc6, tx.rollingSixMonthLabels, 'Income', money),
        if (sources.isNotEmpty) ...[
          const SizedBox(height: 22),
          _donutWithLegend(context, sources, customCats, money,
              centerTitle: money(income), centerCaption: 'Total income'),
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
                  Flexible(
                    child: Text('Income vs expenses',
                        style: AppTypography.labelLarge
                            .copyWith(color: colors.textPrimary)),
                  ),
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
          const SizedBox(height: 24),
          const SectionHeader(label: 'Income by source'),
          const SizedBox(height: 12),
          _group(context, [
            for (final e in sources)
              _categoryRow(context, e.key, e.value, counts[e.key] ?? 0, income,
                  budget, customCats, money, tx,
                  type: 'income'),
          ]),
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
        const SectionHeader(label: 'Category spending trends'),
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
