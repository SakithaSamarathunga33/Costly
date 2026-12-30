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
import '../widgets/charts/sparkline.dart';
import '../widgets/charts/month_bars.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/aurora_backdrop.dart';
import '../widgets/layout/section_header.dart';
import '../widgets/layout/top_fade.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/money/financial_amount.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/where_it_went.dart';
import '../widgets/progress/app_progress_bar.dart';
import 'category_transactions_screen.dart';

part 'analytics/expenses_tab.dart';
part 'analytics/income_tab.dart';
part 'analytics/trends_tab.dart';

enum _Tab { expenses, income, trends }

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  _Tab _tab = _Tab.expenses;
  String? _expandedCategory;

  /// The rows show their amount (false) or their share (true).
  bool _percent = false;

  /// The month a finger is on in the six-month chart (0 = oldest), or null.
  /// While set, the tab's total and caption show that month.
  int? _scrubMonth;

  /// `setState` for the tab extensions in the part files, which may not call
  /// the protected member directly.
  void _update(VoidCallback change) => setState(change);

  Future<void> _pickDateRange(TransactionProvider txProvider) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final monthEnd = DateTime(
        txProvider.selectedMonth.year, txProvider.selectedMonth.month + 1, 0);
    // The picker asserts when the range reaches past lastDate, and this
    // month's end is still ahead of today.
    final initial = txProvider.customDateRange ??
        DateTimeRange(
          start: txProvider.selectedMonth,
          end: monthEnd.isAfter(today) ? today : monthEnd,
        );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: today,
      initialDateRange: initial,
    );
    if (picked != null) txProvider.setCustomDateRange(picked);
  }

  /// Arrow, signed percentage and "from last month". [before] is like for
  /// like (`previousMonthTotal`): the same days of last month while this
  /// month is still running. Neutral ink: green and red only mean money.
  Widget? _trend(BuildContext context, double now, double before) {
    if (before <= 0) return null;
    final pct = (now - before) / before * 100;
    final up = pct >= 0;
    final ink = context.colors.textPrimary.withValues(alpha: 0.75);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(up ? Symbols.north_east_rounded : Symbols.south_east_rounded,
          size: 16, color: ink),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          '${up ? '+' : '−'}${pct.abs().toStringAsFixed(1)}% from last month',
          style: AppTypography.bodyMedium
              .copyWith(color: ink, fontFeatures: AppTypography.tabular),
        ),
      ),
    ]);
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
    // The Expenses and Income tabs put their total and six-month chart in the
    // sky; with nothing recorded the tab shows an empty state instead.
    final income = _tab == _Tab.income;
    final total = income ? tx.filteredTotalIncome : tx.filteredTotalExpenses;
    final six = income
        ? tx.rollingSixMonthIncomeTotals
        : tx.rollingSixMonthExpenseTotals;
    final hasFigure =
        _tab != _Tab.trends && (total > 0 || six.any((v) => v > 0));

    return Scaffold(
      backgroundColor: colors.background,
      body: TopFade(ListView(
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
                  const SizedBox(height: 12),
                  _rangePill(tx, rangeLabel, hasRange),
                  if (hasFigure) ...[
                    const SizedBox(height: 16),
                    // Scrubbing the chart shows that month; no trend then.
                    switch (_figureFor(tx, total, _period(tx, hasRange), six)) {
                      (final amount, final caption) => _figure(
                          context, amount, caption,
                          income: income,
                          trend: _scrubMonth != null || hasRange
                              ? null
                              : _trend(
                                  context,
                                  total,
                                  tx.previousMonthTotal(
                                      income ? 'income' : 'expense'))),
                    },
                    const SizedBox(height: 8),
                    _constellation(context, six, tx.rollingSixMonthLabels,
                        income ? 'Income' : 'Spending', money),
                  ] else if (_tab == _Tab.trends) ...[
                    const SizedBox(height: 14),
                    Text('Six months, category by category',
                        style: AppTypography.bodyMedium.copyWith(
                            color: colors.textPrimary.withValues(alpha: 0.75))),
                  ],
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
                  // A finger still on the old tab's chart never sends its
                  // release, so the scrubbed month is dropped here.
                  onChanged: (t) => setState(() {
                    _tab = t;
                    _scrubMonth = null;
                  }),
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
                      _Tab.expenses => _expensesTab(
                          context, tx, budget, customCats, money, hasRange),
                      _Tab.income =>
                        _incomeTab(context, tx, customCats, money, hasRange),
                      _Tab.trends => _trendsTab(context, tx, customCats, money),
                    },
                  ),
                ),
              ]),
            ),
          ),
        ],
      )),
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
        padding: const EdgeInsets.only(left: 16, right: 12),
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

  /// The tab's total in the sky, signed and in its money colour,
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
                style: AppTypography.bodyMedium.copyWith(
                    color: colors.textPrimary.withValues(alpha: 0.75))),
            if (trend != null) trend,
          ],
        ),
      ],
    );
  }

  /// The total and caption of a tab's figure: [total] over [period], or the
  /// month the chart is being scrubbed on ([six] is that chart's values).
  (double, String) _figureFor(
      TransactionProvider tx, double total, String period, List<double> six) {
    final i = _scrubMonth;
    if (i == null || i >= six.length) return (total, period);
    final m = tx.selectedMonth;
    return (
      six[i],
      DateFormat('MMMM yyyy').format(DateTime(m.year, m.month - (5 - i))),
    );
  }

  /// "This month", the month being viewed, or the custom range: what the
  /// totals on this screen cover.
  String _period(TransactionProvider tx, bool hasRange) => hasRange
      ? 'In this range'
      : tx.isViewingCurrentMonth
          ? 'This month'
          : DateFormat('MMMM yyyy').format(tx.selectedMonth);

  /// The last six months as stars in the sky, joined by a fine line, each
  /// over its month; the newest is the brightest.
  Widget _constellation(BuildContext context, List<double> values,
      List<String> labels, String what, String Function(double) money) {
    void scrub(int? i) {
      if (i != _scrubMonth) _update(() => _scrubMonth = i);
    }

    final colors = context.colors;
    return Column(
      children: [
        Sparkline(
          height: 84,
          strokeWidth: 1.6,
          stars: true,
          values: values.length >= 2 ? values : [0, 0],
          onScrub: values.length >= 2 ? scrub : null,
          lineGradient: [
            colors.lavender.withValues(alpha: 0.55),
            colors.lavender,
          ],
          fillColor: Colors.transparent,
          dotColor: colors.isDark ? Colors.white : colors.primary,
          semanticLabel: '$what over the last six months: '
              '${[
            for (var i = 0; i < values.length; i++)
              '${labels[i]} ${money(values[i])}'
          ].join(', ')}',
        ),
        const SizedBox(height: 4),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final (i, l) in labels.indexed)
                Expanded(
                  child: Text(l,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: AppTypography.bodySmall.copyWith(
                          fontWeight:
                              i == labels.length - 1 ? FontWeight.w600 : null,
                          color: colors.textPrimary.withValues(
                              alpha: i == labels.length - 1 ? 1 : 0.75))),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// "Where it went" / "Where it came from": the split bar, then the rows,
  /// whose figures switch between amount and share.
  List<Widget> _breakdown(String title, List<MapEntry<String, double>> sorted,
          List<Map<String, dynamic>> customCats, List<Widget> rows) =>
      [
        SectionHeader(
          label: title,
          trailingText: _percent ? 'Show amounts' : 'Show %',
          onTrailingTap: () => _update(() => _percent = !_percent),
        ),
        const SizedBox(height: 6),
        CategoryBar(
          height: 20,
          customCategories: customCats,
          parts: [for (final e in sorted) (e.key, e.value)],
        ),
        const SizedBox(height: 8),
        for (final (i, row) in rows.indexed) ...[
          if (i > 0)
            Divider(height: 1, thickness: 1, color: context.colors.border),
          row,
        ],
      ];
}
