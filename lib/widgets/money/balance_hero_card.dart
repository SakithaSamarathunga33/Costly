import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Home hero: gradient r24 card, month switcher, big balance and two flat
/// translucent income/expense tiles.
class BalanceHeroCard extends StatelessWidget {
  const BalanceHeroCard({
    super.key,
    required this.balance,
    required this.income,
    required this.expense,
    this.title = 'Balance this month',
    this.footnote,
    this.monthLabel,
    this.onPrevMonth,
    this.onNextMonth,
    this.onIncomeTap,
    this.onExpenseTap,
    this.currencySymbol = '\$',
  });

  final double balance;
  final double income;
  final double expense;
  final String title;

  /// Optional one-line caption under the tiles (e.g. change vs last month).
  final String? footnote;
  final String? monthLabel;
  final VoidCallback? onPrevMonth;
  final VoidCallback? onNextMonth;
  final VoidCallback? onIncomeTap;
  final VoidCallback? onExpenseTap;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final brightness = Theme.of(context).brightness;
    final negative = balance < 0;
    final abs = balance.abs();

    return Semantics(
      container: true,
      label: '$title${monthLabel == null ? '' : ', $monthLabel'}: '
          '${negative ? 'minus ' : ''}${AppMoneyFormat.currency(currencySymbol, abs)}. '
          'Income ${AppMoneyFormat.currency(currencySymbol, income)}, '
          'expenses ${AppMoneyFormat.currency(currencySymbol, expense)}'
          '${footnote == null ? '' : '. $footnote'}',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          gradient: colors.heroGradient,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          boxShadow: [
            ...AppShadows.floating(brightness),
            ...AppShadows.glow(colors.cardGlow),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelMedium.copyWith(
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ),
                if (monthLabel != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _monthArrow(Symbols.chevron_left_rounded, 'Previous month',
                          onPrevMonth),
                      AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 200),
                        child: Text(
                          monthLabel!,
                          key: ValueKey(monthLabel),
                          style: AppTypography.labelMedium
                              .copyWith(color: Colors.white),
                        ),
                      ),
                      _monthArrow(Symbols.chevron_right_rounded, 'Next month',
                          onNextMonth),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // The figure counts up on first paint and rolls to the new total
            // when the month changes, rather than snapping.
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: abs),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) =>
                  _amount(value, negative: negative),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: _tile(
                    icon: Symbols.south_west_rounded,
                    iconColor: const Color(0xFF86EFAC),
                    label: 'Income',
                    value:
                        '+${AppMoneyFormat.currency(currencySymbol, income)}',
                    onTap: onIncomeTap,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _tile(
                    icon: Symbols.north_east_rounded,
                    iconColor: const Color(0xFFFCA5A5),
                    label: 'Expenses',
                    value:
                        '−${AppMoneyFormat.currency(currencySymbol, expense)}',
                    onTap: onExpenseTap,
                  ),
                ),
              ],
            ),
            if (footnote != null) ...[
              const SizedBox(height: 12),
              Text(
                footnote!,
                style: AppTypography.bodySmall.copyWith(
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 44dp hit target around an 20dp glyph (design asks 48; the row is tight).
  Widget _monthArrow(IconData icon, String label, VoidCallback? onTap) =>
      Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 44,
            child: Icon(icon,
                size: 22,
                color:
                    Colors.white.withValues(alpha: onTap == null ? 0.3 : 0.95)),
          ),
        ),
      );

  /// Big money figure: sign + symbol, whole part, then the cents at title size.
  Widget _amount(double value, {required bool negative}) {
    const tab = [FontFeature.tabularFigures()];
    final whole = NumberFormat('#,##0').format(value.truncate());
    final cents =
        ((value - value.truncate()) * 100).round().toString().padLeft(2, '0');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          '${negative ? '−' : ''}$currencySymbol',
          style: AppTypography.titleLarge.copyWith(
            color: Colors.white.withValues(alpha: 0.72),
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              whole,
              style: AppTypography.displayMoney.copyWith(
                color: Colors.white,
                fontFeatures: tab,
              ),
            ),
          ),
        ),
        const SizedBox(width: 2),
        Text(
          '.$cents',
          style: AppTypography.titleLarge.copyWith(
            color: Colors.white.withValues(alpha: 0.65),
            fontFeatures: tab,
          ),
        ),
      ],
    );
  }

  Widget _tile({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    // Flat translucent tile: no BackdropFilter (blur is costly per frame on
    // mid-range phones and adds nothing over a flat 14% white fill).
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: iconColor.withValues(alpha: 0.22),
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTypography.bodySmall.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        maxLines: 1,
                        style: AppTypography.moneyStyle(MoneySize.body)
                            .copyWith(color: Colors.white),
                      ),
                    ),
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
