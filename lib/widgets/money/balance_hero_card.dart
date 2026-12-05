import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../feedback/tappable.dart';
import '../layout/section_header.dart';
import '../charts/sparkline.dart';
import 'financial_amount.dart';
import 'glass_stat_chip.dart';
import 'money_text.dart';

/// Chart windows offered on the balance card.
enum BalancePeriod {
  week('This Week', Duration(days: 7), 7, 'EEE'),
  month('This Month', Duration(days: 30), 5, 'd MMM'),
  quarter('3 Months', Duration(days: 90), 4, 'MMM'),
  year('This Year', Duration(days: 365), 6, 'MMM');

  const BalancePeriod(this.label, this.window, this.ticks, this.tickFormat);
  final String label;
  final Duration window;

  /// Axis labels under the chart, oldest first, the last one being today.
  final int ticks;
  final String tickFormat;

  List<String> tickLabels(DateTime now) => [
        for (var i = 0; i < ticks; i++)
          DateFormat(tickFormat).format(now.subtract(Duration(
              milliseconds:
                  window.inMilliseconds * (ticks - 1 - i) ~/ (ticks - 1)))),
      ];
}

/// Costly's signature card: r28, the lavender wash (`washGradient`) with a
/// soft brand glow and dark ink, the balance counting up, a trend chip, the period dropdown and an area chart with a
/// day/month axis.
///
/// Income and expense live in their own stat cards below — the hero stays a
/// single number so "how much do I have" reads in one glance.
class BalanceHeroCard extends StatelessWidget {
  const BalanceHeroCard({
    super.key,
    required this.balance,
    required this.series,
    required this.period,
    required this.onPeriodChanged,
    this.title = 'Total balance',
    this.changePercent,
    this.changeCaption = 'from last month',
    this.currencySymbol = '\$',
    this.hidden = false,
    this.onToggleHidden,
  });

  final double balance;

  /// Running-balance points for the selected period, oldest first.
  final List<double> series;
  final BalancePeriod period;
  final ValueChanged<BalancePeriod> onPeriodChanged;
  final String title;

  /// Signed percentage shown in the chip. Hidden when null.
  final double? changePercent;
  final String changeCaption;
  final String currencySymbol;

  /// Masks every figure (the eye toggle) for use in public.
  final bool hidden;

  /// Shows the eye toggle when set.
  final VoidCallback? onToggleHidden;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    final colors = context.colors;
    final negative = balance < 0;
    final formatted = AppMoneyFormat.currency(currencySymbol, balance.abs());
    final ticks = period.tickLabels(DateTime.now());

    return Semantics(
      container: true,
      label: hidden
          ? 'Total balance, hidden'
          : 'Total balance, '
              '${negative ? 'minus ' : ''}$formatted'
              '${changePercent == null ? '' : ', ${changePercent! >= 0 ? 'up' : 'down'} '
                  '${changePercent!.abs().toStringAsFixed(1)} percent $changeCaption'}',
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: colors.washGradient,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: colors.border),
          boxShadow: AppShadows.card(colors),
        ),
        // The sheen bleeds past the padding, so the clip sits on the card edge.
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: Stack(
            children: [
              // Sheen: a soft white bloom off the top-right corner.
              Positioned(
                top: -90,
                right: -70,
                child: IgnorePointer(
                  child: Container(
                    width: 230,
                    height: 230,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          colors.primary
                              .withValues(alpha: colors.isDark ? 0.18 : 0.08),
                          colors.primary.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.7],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: OverlineText(
                                  title,
                                  style: AppTypography.overline.copyWith(
                                      color: ink.withValues(alpha: 0.8)),
                                ),
                              ),
                              if (onToggleHidden != null)
                                Tappable(
                                  label:
                                      hidden ? 'Show balance' : 'Hide balance',
                                  minSize: 40,
                                  radius: AppRadius.full,
                                  onTap: onToggleHidden,
                                  child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: ink.withValues(alpha: 0.14),
                                    ),
                                    child: Icon(
                                      hidden
                                          ? Symbols.visibility_off_rounded
                                          : Symbols.visibility_rounded,
                                      size: 16,
                                      color: ink,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Flexible caps the pill at half the row at 2x text;
                        // Align pins it to the right edge of that half.
                        Flexible(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _PeriodDropdown(
                                value: period, onChanged: onPeriodChanged),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (hidden)
                      Text(
                        '$currencySymbol ••••••',
                        style: AppTypography.moneyStyle(MoneySize.headline)
                            .copyWith(fontSize: 40, color: ink),
                      )
                    else
                      // Counts up on first paint and rolls when the total changes.
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: balance.abs()),
                        duration: AppMotion.of(context, AppMotion.cinematic),
                        curve: AppMotion.standard,
                        builder: (context, value, _) => FinancialAmount(
                          amount: value,
                          currency: currencySymbol,
                          size: FinancialAmountSize.hero,
                          color: ink,
                          mutedColor: ink.withValues(alpha: 0.72),
                          sign: negative ? '−' : null,
                        ),
                      ),
                    const SizedBox(height: 8),
                    // Chip and the "Today" tag share a row so the chart
                    // starts right under them.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          flex: 3,
                          child: changePercent == null
                              ? const SizedBox.shrink()
                              : _TrendChip(
                                  percent: changePercent!,
                                  caption: changeCaption),
                        ),
                        // Pinned to the right edge: the end dot sits on the
                        // last axis column's centre, 20-35px in from that
                        // edge, so the tag always stands over it. Shrinks at
                        // 2x text so the chip keeps 3/5 of the row.
                        if (!hidden)
                          Flexible(
                            flex: 2,
                            child: Align(
                              alignment: Alignment.bottomRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.bottomRight,
                                child: _EndTag(
                                  amount: AppMoneyFormat.currency(
                                      currencySymbol, balance.abs(),
                                      decimalDigits: 0),
                                  negative: negative,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Sparkline(
                      height: 68,
                      values: series.length >= 2
                          ? series
                          : [balance.abs(), balance.abs()],
                      lineGradient: [colors.primary, colors.lavender],
                      fillColor: colors.lavender.withValues(alpha: 0.28),
                      dotColor: colors.lavender,
                      dotRingColor: colors.lavender.withValues(alpha: 0.3),
                      gridLines: ticks.length,
                      gridColor: ink.withValues(alpha: 0.08),
                      semanticLabel: hidden
                          ? 'Balance chart, figures hidden'
                          : series.length >= 2
                              ? 'Balance over ${period.label.toLowerCase()}: from '
                                  '${AppMoneyFormat.currency(currencySymbol, series.first, decimalDigits: 0)} to '
                                  '${AppMoneyFormat.currency(currencySymbol, series.last, decimalDigits: 0)}'
                              : 'Balance history, not enough data yet',
                    ),
                    const SizedBox(height: 6),
                    _Axis(labels: ticks),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrendChip extends StatelessWidget {
  const _TrendChip({required this.percent, required this.caption});

  final double percent;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    final colors = context.colors;
    final up = percent >= 0;
    final tone = up ? colors.income : colors.expense;
    // Wraps rather than overflows when large text puts the caption on its own line.
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 4,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(3, 3, 8, 3),
          decoration: BoxDecoration(
            // Card surface, not a wash: money ink on the lavender end of the
            // gradient falls under AA (3.8:1); on the surface it is 5.5:1.
            color: colors.surface,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tone.withValues(alpha: 0.22),
                ),
                child: Icon(
                  up ? Symbols.north_east_rounded : Symbols.south_east_rounded,
                  size: 12,
                  color: tone,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '${up ? '+' : '−'}${percent.abs().toStringAsFixed(1)}%',
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: tone,
                  fontFeatures: AppTypography.tabular,
                ),
              ),
            ],
          ),
        ),
        Text(
          caption,
          style: AppTypography.bodySmall
              .copyWith(color: ink.withValues(alpha: 0.85)),
        ),
      ],
    );
  }
}

/// "Rs 15,700 / Today" tag over the end of the line.
class _EndTag extends StatelessWidget {
  const _EndTag({required this.amount, required this.negative});

  final String amount;
  final bool negative;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: ink.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: ink.withValues(alpha: 0.18)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${negative ? '−' : ''}$amount',
              style: AppTypography.moneyStyle(MoneySize.title)
                  .copyWith(fontSize: 12, color: ink),
            ),
            Text(
              'Today',
              style: AppTypography.bodySmall
                  .copyWith(fontSize: 10, color: ink.withValues(alpha: 0.75)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tick labels under the chart; the last one (today) sits in a pill.
class _Axis extends StatelessWidget {
  const _Axis({required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: i == labels.length - 1
                        ? BoxDecoration(
                            // Brand purple: white text on it is 6.45:1.
                            color: context.colors.primary,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          )
                        : null,
                    child: Text(
                      labels[i],
                      maxLines: 1,
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 11,
                        fontWeight: i == labels.length - 1
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: i == labels.length - 1
                            ? Colors.white
                            : ink.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PeriodDropdown extends StatelessWidget {
  const _PeriodDropdown({required this.value, required this.onChanged});

  final BalancePeriod value;
  final ValueChanged<BalancePeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    return PopupMenuButton<BalancePeriod>(
      initialValue: value,
      tooltip: 'Balance period',
      position: PopupMenuPosition.under,
      onSelected: (p) {
        if (p == value) return;
        HapticFeedback.selectionClick();
        onChanged(p);
      },
      itemBuilder: (_) => [
        for (final p in BalancePeriod.values)
          PopupMenuItem(value: p, child: Text(p.label)),
      ],
      // The pill stays ~30px tall; the transparent padding around it makes
      // the tap target 44px.
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
          decoration: BoxDecoration(
            color: ink.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(color: ink.withValues(alpha: 0.22)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  value.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall.copyWith(
                      fontSize: 12, fontWeight: FontWeight.w500, color: ink),
                ),
              ),
              const SizedBox(width: 4),
              Icon(Symbols.expand_more_rounded, size: 16, color: ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// Home's balance straight on the aurora, with no card: the figure counting
/// up, the change against the period before, Income / Expenses as two glass
/// chips and the balance line running edge to edge underneath.
class AuroraBalance extends StatelessWidget {
  const AuroraBalance({
    super.key,
    required this.balance,
    required this.series,
    required this.period,
    required this.onPeriodChanged,
    required this.income,
    required this.expenses,
    this.changePercent,
    this.changeCaption = 'vs last month',
    this.currencySymbol = '\$',
    this.hidden = false,
    this.onToggleHidden,
    this.onIncomeTap,
    this.onExpensesTap,
    this.gutter = 20,
  });

  final double balance;

  /// Running-balance points for the selected period, oldest first.
  final List<double> series;
  final BalancePeriod period;
  final ValueChanged<BalancePeriod> onPeriodChanged;

  /// This month's totals for the two chips.
  final double income;
  final double expenses;
  final double? changePercent;
  final String changeCaption;
  final String currencySymbol;
  final bool hidden;
  final VoidCallback? onToggleHidden;
  final VoidCallback? onIncomeTap;
  final VoidCallback? onExpensesTap;

  /// Side padding of the text; the chart ignores it and runs edge to edge.
  final double gutter;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ink = colors.textPrimary;
    // Foreground at 75%, not textSecondary: the glow lowers textSecondary
    // to the edge of AA on the light theme (as on Profile's aurora card).
    final soft = ink.withValues(alpha: 0.75);
    final negative = balance < 0;
    final formatted = AppMoneyFormat.currency(currencySymbol, balance.abs());
    String chip(double v) => hidden
        ? '$currencySymbol ••••'
        : AppMoneyFormat.currency(currencySymbol, v, decimalDigits: 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Total balance',
                  style: AppTypography.bodyMedium.copyWith(color: soft)),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Semantics(
                            label: hidden
                                ? 'Total balance, hidden'
                                : 'Total balance, '
                                    '${negative ? 'minus ' : ''}$formatted',
                            excludeSemantics: true,
                            // Shrinks, never wraps: at 2x text the figure
                            // still reads as one number.
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: hidden
                                  ? Text(
                                      '$currencySymbol ••••••',
                                      style: AppTypography.moneyStyle(
                                              MoneySize.headline)
                                          .copyWith(fontSize: 40, color: ink),
                                    )
                                  : TweenAnimationBuilder<double>(
                                      tween: Tween<double>(
                                          begin: 0, end: balance.abs()),
                                      duration: AppMotion.of(
                                          context, AppMotion.cinematic),
                                      curve: AppMotion.standard,
                                      builder: (context, value, _) =>
                                          FinancialAmount(
                                        amount: value,
                                        currency: currencySymbol,
                                        size: FinancialAmountSize.hero,
                                        color: ink,
                                        mutedColor: ink.withValues(alpha: 0.72),
                                        sign: negative ? '−' : null,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        if (onToggleHidden != null)
                          Tappable(
                            label: hidden ? 'Show balance' : 'Hide balance',
                            minSize: 44,
                            radius: AppRadius.full,
                            onTap: onToggleHidden,
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: ink.withValues(alpha: 0.10),
                              ),
                              child: Icon(
                                hidden
                                    ? Symbols.visibility_rounded
                                    : Symbols.visibility_off_rounded,
                                size: 17,
                                color: ink,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: _PeriodDropdown(
                        value: period, onChanged: onPeriodChanged),
                  ),
                ],
              ),
              if (changePercent case final p? when !hidden) ...[
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: '${p >= 0 ? '+' : '−'}'
                          '${p.abs().toStringAsFixed(1)}% ',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: p >= 0 ? colors.income : colors.expense,
                        fontFeatures: AppTypography.tabular,
                      ),
                    ),
                    TextSpan(text: changeCaption),
                  ]),
                  style: AppTypography.bodyMedium.copyWith(color: soft),
                ),
              ],
              const SizedBox(height: 14),
              // Equal widths when both fit on one line; at large text each
              // grows to its content and they wrap.
              LayoutBuilder(
                builder: (context, box) {
                  // Equal widths when both fit on one line; at large text
                  // each grows to its content and they wrap.
                  final half = (box.maxWidth - 10) / 2;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      GlassStatChip(
                        icon: Symbols.arrow_upward_rounded,
                        hidden: hidden,
                        minWidth: half,
                        label: 'Income',
                        amount: '+${chip(income)}',
                        tone: colors.income,
                        onTap: onIncomeTap,
                      ),
                      GlassStatChip(
                        icon: Symbols.arrow_downward_rounded,
                        hidden: hidden,
                        minWidth: half,
                        label: 'Expenses',
                        amount: '−${chip(expenses)}',
                        tone: colors.expense,
                        onTap: onExpensesTap,
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Sparkline(
          height: 64,
          strokeWidth: 2,
          values: series.length >= 2 ? series : [balance.abs(), balance.abs()],
          lineGradient: [colors.primary, colors.lavender],
          fillColor:
              colors.lavender.withValues(alpha: colors.isDark ? 0.22 : 0.3),
          semanticLabel: hidden
              ? 'Balance chart, figures hidden'
              : series.length >= 2
                  ? 'Balance over ${period.label.toLowerCase()}: from '
                      '${AppMoneyFormat.currency(currencySymbol, series.first, decimalDigits: 0)} to '
                      '${AppMoneyFormat.currency(currencySymbol, series.last, decimalDigits: 0)}'
                  : 'Balance history, not enough data yet',
        ),
      ],
    );
  }
}
