import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../feedback/tappable.dart';
import '../inputs/menu_choice.dart';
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

class _PeriodDropdown extends StatelessWidget {
  const _PeriodDropdown({required this.value, required this.onChanged});

  final BalancePeriod value;
  final ValueChanged<BalancePeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.textPrimary;
    return PopupMenuButton<BalancePeriod>(
      tooltip: 'Balance period',
      onSelected: (p) {
        if (p == value) return;
        HapticFeedback.selectionClick();
        onChanged(p);
      },
      itemBuilder: (context) => [
        for (final p in BalancePeriod.values)
          menuChoice(context, value: p, label: p.label, selected: p == value),
      ],
      // The pill stays ~30px tall; the transparent space around it makes
      // the tap target 44px.
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          widthFactor: 1,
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
      ),
    );
  }
}

/// Home's balance straight on the aurora, with no card: the figure counting
/// up, the change against the period before, Income / Expenses as two glass
/// chips and the balance line running edge to edge underneath.
class AuroraBalance extends StatefulWidget {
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
  State<AuroraBalance> createState() => _AuroraBalanceState();
}

class _AuroraBalanceState extends State<AuroraBalance> {
  /// The chart point a finger is on (after Revolut's graph drag, Open UI
  /// 1667894422), or null. While set, the figure is the balance then and the
  /// label names the day; nothing scrubs while the balance is hidden.
  int? _scrub;

  /// When chart point [i] of [count] was measured: the end of its slice of
  /// the period's window (`TransactionProvider.balanceSeries`).
  static String _pointDay(BalancePeriod period, int i, int count) {
    final window = period.window;
    final at = DateTime.now()
        .subtract(window)
        .add(Duration(milliseconds: window.inMilliseconds * (i + 1) ~/ count));
    return DateFormat(switch (period) {
      BalancePeriod.week || BalancePeriod.month => 'EEE, d MMM',
      _ => 'd MMM yyyy',
    })
        .format(at);
  }

  @override
  Widget build(BuildContext context) {
    final balance = widget.balance;
    final series = widget.series;
    final period = widget.period;
    final income = widget.income;
    final expenses = widget.expenses;
    final changePercent = widget.changePercent;
    final changeCaption = widget.changeCaption;
    final currencySymbol = widget.currencySymbol;
    final hidden = widget.hidden;
    final onToggleHidden = widget.onToggleHidden;
    final gutter = widget.gutter;
    final canScrub = !hidden && series.length >= 2;
    // Hiding the balance (or the chart losing its points) mid-drag never
    // sends a release; drop the point so it cannot reappear later.
    if (!canScrub || (_scrub ?? 0) >= series.length) _scrub = null;
    final at = _scrub;
    final shown = at == null ? balance : series[at];
    final day = at == null ? null : _pointDay(period, at, series.length);
    final colors = context.colors;
    final ink = colors.textPrimary;
    // Foreground at 75%, not textSecondary: the glow lowers textSecondary
    // to the edge of AA on the light theme (as on Profile's aurora card).
    final soft = ink.withValues(alpha: 0.75);
    final large = MediaQuery.textScalerOf(context).scale(16) / 16 > 1.3;
    final dropdown =
        _PeriodDropdown(value: period, onChanged: widget.onPeriodChanged);
    final negative = shown < 0;
    final formatted = AppMoneyFormat.currency(currencySymbol, shown.abs());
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
              // The figure's own label below already says "Total balance".
              ExcludeSemantics(
                child: Text(day == null ? 'Total balance' : 'On $day',
                    style: AppTypography.bodyMedium.copyWith(color: soft)),
              ),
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
                                : '${day == null ? 'Total balance' : 'Balance on $day'}, '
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
                                          begin: 0, end: shown.abs()),
                                      // Follows a scrubbing finger at once,
                                      // then eases back to today's balance.
                                      duration: at != null
                                          ? Duration.zero
                                          : AppMotion.of(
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
                  if (!large) ...[
                    const SizedBox(width: 8),
                    dropdown,
                  ],
                ],
              ),
              // At large text the pill would squeeze the figure and cut its
              // own label, so it gets a row of its own.
              if (large) dropdown,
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
                        onTap: widget.onIncomeTap,
                      ),
                      GlassStatChip(
                        icon: Symbols.arrow_downward_rounded,
                        hidden: hidden,
                        minWidth: half,
                        label: 'Expenses',
                        amount: '−${chip(expenses)}',
                        tone: colors.expense,
                        onTap: widget.onExpensesTap,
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
          onScrub: canScrub
              ? (i) {
                  if (i != _scrub) setState(() => _scrub = i);
                }
              : null,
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
