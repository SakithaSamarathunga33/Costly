import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../feedback/tappable.dart';
import '../layout/section_header.dart';
import '../charts/sparkline.dart';
import 'financial_amount.dart';
import 'money_text.dart';

/// Sparkline windows offered on the balance card.
enum BalancePeriod {
  week('1W', Duration(days: 7)),
  month('1M', Duration(days: 30)),
  quarter('3M', Duration(days: 90)),
  year('1Y', Duration(days: 365));

  const BalancePeriod(this.label, this.window);
  final String label;
  final Duration window;
}

/// The one gradient element on Home: r28 brand card with a sheen, the balance
/// counting up, a trend chip, a sparkline and the period selector.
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
    this.changeCaption = 'this month',
    this.currencySymbol = '\$',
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

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final negative = balance < 0;

    return Semantics(
      container: true,
      label: 'Total balance, '
          '${negative ? 'minus ' : ''}'
          '${AppMoneyFormat.currency(currencySymbol, balance.abs())}'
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
                          Colors.white.withValues(alpha: 0.22),
                          Colors.white.withValues(alpha: 0),
                        ],
                        stops: const [0, 0.7],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OverlineText(
                      title,
                      style: AppTypography.overline
                          .copyWith(color: Colors.white.withValues(alpha: 0.8)),
                    ),
                    const SizedBox(height: 14),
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
                    if (changePercent != null) ...[
                      const SizedBox(height: 10),
                      _TrendChip(
                          percent: changePercent!, caption: changeCaption),
                    ],
                    const SizedBox(height: 10),
                    Sparkline(
                      values: series.length >= 2
                          ? series
                          : [balance.abs(), balance.abs()],
                      lineGradient: [
                        const Color(0xFFC4B5FD),
                        colors.gold,
                      ],
                      fillColor: Colors.white.withValues(alpha: 0.28),
                      dotColor: const Color(0xFFFBBF24),
                      dotRingColor: Colors.white,
                      semanticLabel: series.length >= 2
                          ? 'Balance over ${period.label}: from '
                              '${AppMoneyFormat.currency(currencySymbol, series.first, decimalDigits: 0)} to '
                              '${AppMoneyFormat.currency(currencySymbol, series.last, decimalDigits: 0)}'
                          : 'Balance history, not enough data yet',
                    ),
                    const SizedBox(height: 10),
                    _PeriodSelector(value: period, onChanged: onPeriodChanged),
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
    // Wraps rather than overflows when large text puts the caption on its own line.
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                up
                    ? Symbols.trending_up_rounded
                    : Symbols.trending_down_rounded,
                size: 14,
                color: Colors.white,
              ),
              const SizedBox(width: 4),
              Text(
                '${up ? '+' : '−'}${percent.abs().toStringAsFixed(1)}%',
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  fontFeatures: AppTypography.tabular,
                ),
              ),
            ],
          ),
        ),
        Text(
          caption,
          style: AppTypography.bodySmall
              .copyWith(color: Colors.white.withValues(alpha: 0.8)),
        ),
      ],
    );
  }
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({required this.value, required this.onChanged});

  final BalancePeriod value;
  final ValueChanged<BalancePeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      children: [
        for (final p in BalancePeriod.values)
          Tappable(
            selected: p == value,
            label: '${p.label} balance history',
            radius: AppRadius.full,
            onTap: () {
              if (p == value) return;
              HapticFeedback.selectionClick();
              onChanged(p);
            },
            child: AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.smooth),
              curve: AppMotion.standard,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: p == value
                    ? Colors.white.withValues(alpha: 0.20)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Text(
                p.label,
                style: AppTypography.bodySmall.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: p == value ? 1 : 0.85),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
