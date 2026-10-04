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

/// The one gradient element on Home: r28 brand card with a sheen, the balance
/// counting up, a trend chip, the period dropdown and an area chart with a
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

  static const _up = Color(0xFF6EE7B7);
  static const _down = Color(0xFFFDA4AF);

  @override
  Widget build(BuildContext context) {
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
          gradient: colors.heroGradient,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          boxShadow: AppShadows.hero(colors),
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
                          Colors.white.withValues(alpha: 0.18),
                          Colors.white.withValues(alpha: 0),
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
                                      color:
                                          Colors.white.withValues(alpha: 0.8)),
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
                                      color:
                                          Colors.white.withValues(alpha: 0.14),
                                    ),
                                    child: Icon(
                                      hidden
                                          ? Symbols.visibility_off_rounded
                                          : Symbols.visibility_rounded,
                                      size: 16,
                                      color: Colors.white,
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
                            .copyWith(fontSize: 40, color: Colors.white),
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
                          color: Colors.white,
                          mutedColor: Colors.white.withValues(alpha: 0.72),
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
                      lineGradient: const [Color(0xFFC4B5FD), Colors.white],
                      fillColor: const Color(0xFFC4B5FD).withValues(alpha: 0.4),
                      dotColor: Colors.white,
                      dotRingColor: Colors.white.withValues(alpha: 0.35),
                      gridLines: ticks.length,
                      gridColor: Colors.white.withValues(alpha: 0.12),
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
    final up = percent >= 0;
    final tone = up ? BalanceHeroCard._up : BalanceHeroCard._down;
    // Wraps rather than overflows when large text puts the caption on its own line.
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 4,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(3, 3, 8, 3),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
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
              .copyWith(color: Colors.white.withValues(alpha: 0.85)),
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
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${negative ? '−' : ''}$amount',
              style: AppTypography.moneyStyle(MoneySize.title)
                  .copyWith(fontSize: 12, color: Colors.white),
            ),
            Text(
              'Today',
              style: AppTypography.bodySmall.copyWith(
                  fontSize: 10, color: Colors.white.withValues(alpha: 0.75)),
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
                            // violet-600: white text on it passes AA.
                            color: const Color(0xFF7C3AED),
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
                        color: Colors.white.withValues(
                            alpha: i == labels.length - 1 ? 1 : 0.75),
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
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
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
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.white),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Symbols.expand_more_rounded,
                size: 16, color: Colors.white),
          ],
        ),
      ),
    );
  }
}
