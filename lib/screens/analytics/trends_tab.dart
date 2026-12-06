part of '../analytics.dart';

/// Trends tab of the Analytics screen, split out of `analytics.dart`.
extension _Trendstab on _AnalyticsScreenState {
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
      onTap: () => _update(() {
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
