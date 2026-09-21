import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../layout/app_card.dart';
import 'money_text.dart';

/// Design stat card: r20 bordered card — tinted icon container, accent bar,
/// uppercase label, amount, mini sparkline, trend line.
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.amount,
    this.type = MoneyType.neutral,
    this.currencySymbol = '\$',
    this.trendText,
    this.trendColor,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final double amount;
  final MoneyType type;
  final String currencySymbol;
  final String? trendText;
  final Color? trendColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = type == MoneyType.income
        ? colors.income
        : type == MoneyType.expense
            ? colors.expense
            : colors.primary;

    return AppCard(
      radius: 20,
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left accent bar
              Container(width: 3, color: accent.withValues(alpha: 0.7)),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          // Tinted icon container
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(icon, color: accent, size: 17),
                          ),
                          const Spacer(),
                          // Mini sparkline
                          _Sparkline(color: accent),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        label.toUpperCase(),
                        style: AppTypography.labelSmall.copyWith(
                          color: colors.textSecondary,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 5),
                      MoneyText(
                        amount: amount,
                        size: MoneySize.title,
                        currencySymbol: currencySymbol,
                        showSign: false,
                      ),
                      if (trendText != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          trendText!,
                          style: AppTypography.labelSmall.copyWith(
                            letterSpacing: 0,
                            fontWeight: FontWeight.w600,
                            color: trendColor ?? colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tiny 5-bar decorative sparkline rendered with colour-matched gradient bars.
class _Sparkline extends StatelessWidget {
  const _Sparkline({required this.color});

  final Color color;

  static const _heights = [6.0, 10.0, 7.0, 13.0, 9.0];

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _heights.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Container(
            width: 3,
            height: _heights[i],
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.3 + 0.14 * i),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ],
    );
  }
}
