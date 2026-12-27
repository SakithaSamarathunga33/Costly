part of '../analytics.dart';

/// Expenses tab of the Analytics screen, split out of `analytics.dart`.
extension _Expensestab on _AnalyticsScreenState {
  Widget _expensesTab(
    BuildContext context,
    TransactionProvider tx,
    BudgetProvider budget,
    List<Map<String, dynamic>> customCats,
    String Function(double) money,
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
        : _trendChip(context, total, tx.previousMonthTotal('expense'),
            upIsGood: false);
    final top = sorted.isEmpty ? null : sorted.first;
    final topShare =
        top == null || total <= 0 ? 0 : (top.value / total * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Scrubbing the chart shows that month; no trend chip then.
        switch (_figureFor(tx, total, _period(tx, hasRange),
            tx.rollingSixMonthExpenseTotals)) {
          (final amount, final caption) => _figure(context, amount, caption,
              income: false, trend: _scrubMonth == null ? trend : null),
        },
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
            onChanged: (v) => _update(() => _percent = v),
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
        onTap: () => _update(() => _expandedCategory = open ? null : name),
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
                // Only the three biggest fit here; the rest are a tap away.
                if (n > 3)
                  Tappable(
                    label: 'See all $n transactions',
                    minSize: 44,
                    radius: AppRadius.md,
                    onTap: () => Navigator.pushNamed(
                        context, '/category_transactions',
                        arguments: CategoryTransactionsArgs(
                            category: name,
                            type: type,
                            period: _period(tx, tx.hasCustomRange))),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(
                        child: Text('See all $n transactions',
                            style: AppTypography.labelLarge
                                .copyWith(color: colors.lavender)),
                      ),
                      const SizedBox(width: 4),
                      Icon(Symbols.arrow_forward_rounded,
                          size: 18, color: colors.lavender),
                    ]),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
