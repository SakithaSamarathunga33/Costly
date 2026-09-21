import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';

/// Home hero: 3-stop gradient r24 card, animated month switcher, big balance
/// and two glassmorphic income/expense tiles.
class BalanceHeroCard extends StatelessWidget {
  const BalanceHeroCard({
    super.key,
    required this.balance,
    required this.income,
    required this.expense,
    this.title = 'Balance this month',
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
    final whole = NumberFormat('#,##0').format(abs.truncate());
    final cents = ((abs - abs.truncate()) * 100).round().toString().padLeft(2, '0');
    const tab = [FontFeature.tabularFigures()];

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: colors.heroGradient,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: [
          ...AppShadows.floating(brightness),
          ...AppShadows.glow(colors.cardGlow),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Decorative blob — top-right
          Positioned(
            right: -58,
            top: -66,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
          ),
          // Decorative blob — bottom-left
          Positioned(
            left: -40,
            bottom: -50,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelSmall.copyWith(
                        color: Colors.white.withValues(alpha: 0.75),
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  if (monthLabel != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _monthArrow(Icons.chevron_left_rounded, onPrevMonth),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.3),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          ),
                          child: Text(
                            monthLabel!,
                            key: ValueKey(monthLabel),
                            style: AppTypography.labelMedium.copyWith(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                          ),
                        ),
                        _monthArrow(Icons.chevron_right_rounded, onNextMonth),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${negative ? '−' : ''}$currencySymbol',
                    style: AppTypography.labelLarge.copyWith(
                      fontSize: 22,
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        whole,
                        style: AppTypography.displayMoney.copyWith(
                          letterSpacing: -1.2,
                          height: 1.05,
                          color: Colors.white,
                          fontFeatures: tab,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '.$cents',
                    style: AppTypography.labelLarge.copyWith(
                      fontSize: 20,
                      color: Colors.white.withValues(alpha: 0.65),
                      fontFeatures: tab,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: _tile(
                      icon: Icons.arrow_upward_rounded,
                      iconColor: const Color(0xFF86EFAC),
                      label: 'INCOME',
                      value: '+${AppMoneyFormat.currency(currencySymbol, income)}',
                      onTap: onIncomeTap,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _tile(
                      icon: Icons.arrow_downward_rounded,
                      iconColor: const Color(0xFFFCA5A5),
                      label: 'EXPENSES',
                      value: '−${AppMoneyFormat.currency(currencySymbol, expense)}',
                      onTap: onExpenseTap,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _monthArrow(IconData icon, VoidCallback? onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Icon(icon,
              size: 18,
              color: Colors.white.withValues(alpha: onTap == null ? 0.28 : 0.9)),
        ),
      );

  Widget _tile({
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    VoidCallback? onTap,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Material(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.18),
                  width: 1,
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: iconColor.withValues(alpha: 0.20),
                    ),
                    child: Icon(icon, size: 15, color: iconColor),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: AppTypography.labelSmall.copyWith(
                            fontSize: 10,
                            letterSpacing: 0.8,
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                        Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLarge.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
