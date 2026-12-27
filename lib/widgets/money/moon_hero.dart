import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/moon_budget.dart';
import '../feedback/tappable.dart';
import '../layout/moon_sky.dart';
import 'financial_amount.dart';
import 'money_text.dart';

/// The figures on Home's sky, left of the moon: what is left to spend (or the
/// total balance while there is no [budget]), and the total balance under it.
class MoonHero extends StatelessWidget {
  const MoonHero({
    super.key,
    required this.budget,
    required this.balance,
    required this.currencySymbol,
    required this.hidden,
    required this.onToggleHidden,
    required this.onBudgetTap,
    required this.onBalanceTap,
  });

  /// Null while no budget is set for this month.
  final MoonBudget? budget;
  final double balance;
  final String currencySymbol;
  final bool hidden;
  final VoidCallback onToggleHidden;
  final VoidCallback onBudgetTap;
  final VoidCallback onBalanceTap;

  /// Home's header row above this, with the gap over it.
  static const double headerHeight = 50;

  String _money(double v, [int? digits]) =>
      AppMoneyFormat.currency(currencySymbol, v, decimalDigits: digits);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final width = MediaQuery.sizeOf(context).width;
    final scaler = MediaQuery.textScalerOf(context);
    final large = scaler.scale(16) / 16 > 1.3;
    // The moon, in this widget's own coordinates.
    final moon = MoonSky.moonRect(width, 0).translate(0, -headerHeight);
    final room = large
        ? width - 2 * AppSpacing.gutter
        : moon.left - AppSpacing.gutter - 12;
    final budget = this.budget;
    return Stack(
      children: [
        if (budget != null && !hidden && !large)
          Positioned.fill(
            child: CustomPaint(
              painter: PhaseLabelPainter(
                label: budget.percentLabel,
                at: moon.center + Offset(-moon.width * 0.4, -moon.width * 0.3),
                ink: colors.textPrimary,
                scaler: scaler,
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              // At large text the figures go below the moon, not beside it.
              large ? moon.bottom + 12 : moon.top + moon.width * 0.3,
              AppSpacing.gutter,
              0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: room),
                child: budget == null
                    ? _balance(context, main: true)
                    : _left(context, budget, large: large),
              ),
              SizedBox(height: large ? 20 : width * 0.09),
              budget == null
                  ? Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [_setBudget(colors), _eye(colors)],
                    )
                  : _balance(context),
            ],
          ),
        ),
      ],
    );
  }

  Widget _setBudget(AppColors colors) => Tappable(
        label: 'Set a budget',
        minSize: 48,
        radius: AppRadius.full,
        onTap: onBudgetTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(color: colors.border),
          ),
          child: Text('Set a budget',
              style: AppTypography.labelLarge.copyWith(color: colors.lavender)),
        ),
      );

  Widget _left(BuildContext context, MoonBudget b, {required bool large}) {
    final colors = context.colors;
    // 75% ink, not textSecondary: AA on the artwork.
    final soft = colors.textPrimary.withValues(alpha: 0.75);
    final over = b.over && !hidden;
    final near = !hidden && !over && b.lit <= 0.2;
    final caption = over ? 'Over budget by' : 'Left to spend';
    final amount = b.left.abs();
    final note = hidden
        ? 'Amounts are hidden'
        : over
            ? 'of ${_money(b.limit, 0)} this month'
            : b.days == 1
                ? 'For today, the last day'
                : '${_money(b.perDay, 0)} a day for ${b.days}\u00A0days';
    return Tappable(
      label: hidden
          ? 'Left to spend, hidden. Open budget'
          : '$caption ${_money(amount, 0)}, ${b.percentLabel}, $note. '
              'Open budget',
      minSize: 48,
      radius: AppRadius.md,
      onTap: onBudgetTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (over || near) ...[
              Icon(over ? Symbols.error_rounded : Symbols.warning_rounded,
                  size: 18, color: over ? colors.danger : colors.gold),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(caption,
                  style: AppTypography.bodyLarge
                      .copyWith(color: over ? colors.danger : soft)),
            ),
          ]),
          const SizedBox(height: 2),
          if (hidden)
            _masked(colors, 40)
          else
            TweenAnimationBuilder<double>(
              // Counts down from the whole budget as the moon wanes with it.
              // Waits with it too, while the splash hands over.
              tween: Tween(
                  begin: over ? 0 : b.limit,
                  end: TickerMode.valuesOf(context).enabled
                      ? amount
                      : over
                          ? 0
                          : b.limit),
              duration:
                  AppMotion.of(context, const Duration(milliseconds: 1600)),
              curve: Curves.easeInOutCubic,
              builder: (_, v, __) => FinancialAmount(
                amount: v,
                currency: currencySymbol,
                showDecimals: false,
                color: over ? colors.danger : colors.textPrimary,
                mutedColor: over ? colors.danger : soft,
              ),
            ),
          const SizedBox(height: 4),
          Text(note, style: AppTypography.bodySmall.copyWith(color: soft)),
          if (large && !hidden) ...[
            const SizedBox(height: 4),
            Text(b.percentLabel,
                style: AppTypography.labelLarge
                    .copyWith(color: colors.textPrimary)),
          ],
        ],
      ),
    );
  }

  Widget _masked(AppColors colors, double size) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '$currencySymbol ••••••',
          style: AppTypography.moneyStyle(MoneySize.headline)
              .copyWith(fontSize: size, color: colors.textPrimary),
        ),
      );

  Widget _balance(BuildContext context, {bool main = false}) {
    final colors = context.colors;
    final soft = colors.textPrimary.withValues(alpha: 0.75);
    return Row(
      children: [
        Flexible(
          child: Tappable(
            label: hidden
                ? 'Total balance, hidden. Show chart'
                : 'Total balance ${balance < 0 ? 'minus ' : ''}'
                    '${_money(balance.abs())}. Show chart',
            minSize: 48,
            radius: AppRadius.md,
            onTap: onBalanceTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text('Total balance',
                        style: (main
                                ? AppTypography.bodyLarge
                                : AppTypography.bodyMedium)
                            .copyWith(color: soft)),
                  ),
                  Icon(Symbols.chevron_right_rounded, size: 18, color: soft),
                ]),
                const SizedBox(height: 2),
                if (hidden)
                  _masked(colors, main ? 40 : 22)
                else
                  FinancialAmount(
                    amount: balance.abs(),
                    currency: currencySymbol,
                    size: main
                        ? FinancialAmountSize.hero
                        : FinancialAmountSize.card,
                    sign: balance < 0 ? '−' : null,
                    color: colors.textPrimary,
                    mutedColor: soft,
                  ),
              ],
            ),
          ),
        ),
        // As the main figure it needs the width; the eye is under it then.
        if (!main) _eye(colors),
      ],
    );
  }

  Widget _eye(AppColors colors) => Tappable(
        label: hidden ? 'Show amounts' : 'Hide amounts',
        minSize: 48,
        radius: AppRadius.full,
        onTap: onToggleHidden,
        child: Icon(
            hidden
                ? Symbols.visibility_rounded
                : Symbols.visibility_off_rounded,
            size: 20,
            color: colors.textPrimary.withValues(alpha: 0.75)),
      );
}

/// "49% left" with a hairline to the moon's lit edge. The figure's own label
/// reads it out.
class PhaseLabelPainter extends CustomPainter {
  const PhaseLabelPainter({
    required this.label,
    required this.at,
    required this.ink,
    required this.scaler,
  });

  final String label;
  final Offset at;
  final Color ink;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final text = TextPainter(
      text: TextSpan(
          text: label, style: AppTypography.labelLarge.copyWith(color: ink)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final elbow = at + const Offset(-18, -18);
    final left = elbow.dx - text.width - 8;
    final line = Paint()
      ..color = ink.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(left, elbow.dy), elbow, line);
    canvas.drawLine(elbow, at, line);
    canvas.drawCircle(at, 3, Paint()..color = ink);
    text.paint(canvas, Offset(left, elbow.dy - text.height - 3));
    text.dispose();
  }

  @override
  bool shouldRepaint(PhaseLabelPainter old) =>
      old.label != label ||
      old.at != at ||
      old.ink != ink ||
      old.scaler != scaler;
}
