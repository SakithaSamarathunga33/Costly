import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({super.key, required this.currentIndex, this.visible = true});

  final int currentIndex;
  final bool visible;

  static const _tabs = [
    (label: 'Home', route: '/home_dashboard', icon: PhosphorIconsRegular.house, iconFilled: PhosphorIconsFill.house),
    (label: 'History', route: '/transactions_history', icon: PhosphorIconsRegular.receipt, iconFilled: PhosphorIconsFill.receipt),
    (label: 'Analytics', route: '/analytics', icon: PhosphorIconsRegular.chartBar, iconFilled: PhosphorIconsFill.chartBar),
    (label: 'Profile', route: '/profile', icon: PhosphorIconsRegular.userCircle, iconFilled: PhosphorIconsFill.userCircle),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Positioned(
      left: AppSpacing.lg,
      right: AppSpacing.lg,
      bottom: AppSpacing.lg,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 220),
        offset: visible ? Offset.zero : const Offset(0, 1.4),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Container(
              height: 72,
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.full),
                boxShadow: AppShadows.floating(Theme.of(context).brightness),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _tab(context, 0),
                  _tab(context, 1),
                  const SizedBox(width: 56),
                  _tab(context, 2),
                  _tab(context, 3),
                ],
              ),
            ),
            Positioned(
              top: -20,
              child: GestureDetector(
                onTap: () => Navigator.pushNamed(context, '/add_expense'),
                child: Container(
                  width: 56, height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: colors.brandGradient),
                    boxShadow: AppShadows.floating(Theme.of(context).brightness),
                  ),
                  child: const Icon(Icons.add, color: Colors.white, size: 26),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int index) {
    final colors = context.colors;
    final tab = _tabs[index];
    final active = index == currentIndex;
    return GestureDetector(
      onTap: active ? null : () => Navigator.pushReplacementNamed(context, tab.route),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 6),
        decoration: BoxDecoration(
          color: active ? colors.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(active ? tab.iconFilled : tab.icon, size: 22, color: active ? colors.primary : colors.textSecondary),
            if (active) ...[
              const SizedBox(height: 2),
              Text(tab.label, style: AppTypography.labelSmall.copyWith(color: colors.primary, fontSize: 10)),
            ],
          ],
        ),
      ),
    );
  }
}
