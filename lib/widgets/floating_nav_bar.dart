import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'quick_add_sheet.dart';

const double kFloatingNavBarClearance = 110;

/// Design nav: floating pill (h64) — Home · History · [gradient +] · Stats · You.
/// The active tab expands into a tinted pill with its label; "+" opens the quick-add sheet.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({super.key, required this.currentIndex, this.visible = true});

  final int currentIndex;
  final bool visible;

  static const _tabs = [
    (label: 'Home', route: '/home_dashboard', icon: Icons.home_outlined, iconFilled: Icons.home_rounded),
    (label: 'History', route: '/transactions_history', icon: Icons.receipt_long_outlined, iconFilled: Icons.receipt_long_rounded),
    (label: 'Stats', route: '/analytics', icon: Icons.insert_chart_outlined_rounded, iconFilled: Icons.insert_chart_rounded),
    (label: 'You', route: '/profile', icon: Icons.person_outline_rounded, iconFilled: Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final brightness = Theme.of(context).brightness;
    return Positioned(
      left: AppSpacing.xl,
      right: AppSpacing.xl,
      bottom: 22,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 220),
        offset: visible ? Offset.zero : const Offset(0, 1.6),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(color: colors.border),
            boxShadow: AppShadows.floating(brightness),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _tab(context, 0),
              _tab(context, 1),
              GestureDetector(
                onTap: () => showQuickAddSheet(context),
                child: Container(
                  width: 54,
                  height: 54,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: colors.gradient,
                    boxShadow: AppShadows.floating(brightness),
                  ),
                  child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
                ),
              ),
              _tab(context, 2),
              _tab(context, 3),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int index) {
    final colors = context.colors;
    final tab = _tabs[index];
    final active = index == currentIndex;
    return Semantics(
      button: true,
      selected: active,
      label: tab.label,
      child: GestureDetector(
        onTap: active ? null : () => Navigator.pushReplacementNamed(context, tab.route),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 40, minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: active ? colors.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(active ? tab.iconFilled : tab.icon, size: 22, color: active ? colors.primary : colors.textSecondary),
              if (active) ...[
                const SizedBox(width: 7),
                Text(tab.label, style: AppTypography.labelMedium.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: colors.primary)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
