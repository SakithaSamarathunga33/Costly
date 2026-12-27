part of '../analytics.dart';

/// Income tab of the Analytics screen, split out of `analytics.dart`.
extension _Incometab on _AnalyticsScreenState {
  Widget _incomeTab(
    BuildContext context,
    TransactionProvider tx,
    List<Map<String, dynamic>> customCats,
    String Function(double) money,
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
        : _trendChip(context, income, tx.previousMonthTotal('income'),
            upIsGood: true);

    final counts = <String, int>{};
    for (final t in tx.filteredTransactions.where((t) => t.type == 'income')) {
      counts[t.category] = (counts[t.category] ?? 0) + 1;
    }
    final budget = Provider.of<BudgetProvider>(context, listen: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Scrubbing the chart shows that month; no trend chip then.
        switch (_figureFor(tx, income, _period(tx, hasRange), inc6)) {
          (final amount, final caption) => _figure(context, amount, caption,
              income: true, trend: _scrubMonth == null ? trend : null),
        },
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
}
