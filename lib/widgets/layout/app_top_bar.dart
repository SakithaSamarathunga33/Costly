import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../feedback/tappable.dart';

enum _Variant { large, standard, selection }

/// The app's three top bars:
///
/// * `large` — a 32/600 Geist screen title, left aligned, with optional round
///   action buttons on the right.
/// * `standard` — a 40px circular back/close button then a 26/600 title, with
///   an optional muted [subtitle] line under it.
/// * `selection` — close · "N selected" · Select all · Delete.
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar.large({super.key, required this.title, this.actions})
      : _variant = _Variant.large,
        subtitle = null,
        closeIcon = false,
        onBack = null,
        count = null,
        onClose = null,
        onSelectAll = null,
        onDelete = null;

  const AppTopBar.standard({
    super.key,
    required this.title,
    this.onBack,
    this.actions,
    this.closeIcon = false,
    this.subtitle,
  })  : _variant = _Variant.standard,
        count = null,
        onClose = null,
        onSelectAll = null,
        onDelete = null;

  const AppTopBar.selection({
    super.key,
    required this.count,
    required this.onClose,
    required this.onSelectAll,
    required this.onDelete,
  })  : _variant = _Variant.selection,
        closeIcon = false,
        title = null,
        subtitle = null,
        onBack = null,
        actions = null;

  final _Variant _variant;
  final String? title;

  /// Muted line under a standard bar's title.
  final String? subtitle;
  final VoidCallback? onBack;
  final bool closeIcon;
  final List<Widget>? actions;
  final int? count;
  final VoidCallback? onClose;
  final VoidCallback? onSelectAll;
  final VoidCallback? onDelete;

  double get _height => subtitle == null ? 64 : 80;

  @override
  Size get preferredSize => Size.fromHeight(_height);

  AppBar _bar(AppColors colors,
          {required Widget title, List<Widget>? actions}) =>
      AppBar(
        toolbarHeight: _height,
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: AppSpacing.gutter,
        title: title,
        actions: [...?actions, const SizedBox(width: AppSpacing.gutter)],
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return switch (_variant) {
      _Variant.large => _bar(
          colors,
          title: Text(
            title!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                AppTypography.screenTitle.copyWith(color: colors.textPrimary),
          ),
          actions: actions,
        ),
      _Variant.standard => _bar(
          colors,
          title: Row(
            children: [
              CircleIconButton(
                icon: closeIcon
                    ? Symbols.close_rounded
                    : Symbols.arrow_back_rounded,
                label: closeIcon ? 'Close' : 'Back',
                onTap: onBack ?? () => Navigator.maybePop(context),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.screenTitle
                          .copyWith(fontSize: 26, color: colors.textPrimary),
                    ),
                    // Decorative, and the bar's height is fixed: dropped
                    // at large text so the title never overflows.
                    if (subtitle != null &&
                        MediaQuery.textScalerOf(context).scale(1) <= 1.3)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyMedium
                            .copyWith(color: colors.textSecondary),
                      ),
                  ],
                ),
              ),
            ],
          ),
          actions: actions,
        ),
      _Variant.selection => _bar(
          colors,
          title: Row(
            children: [
              CircleIconButton(
                icon: Symbols.close_rounded,
                label: 'Cancel selection',
                onTap: onClose,
              ),
              const SizedBox(width: 12),
              // Flexible so a large text scale ellipsises instead of
              // overflowing into Select all / Delete.
              Flexible(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    '$count selected',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.titleMedium
                        .copyWith(color: colors.textPrimary),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: onSelectAll,
              child: Text('Select all',
                  style: AppTypography.labelMedium
                      .copyWith(color: colors.lavender)),
            ),
            IconButton(
              tooltip: 'Delete selected',
              icon:
                  Icon(Symbols.delete_rounded, size: 23, color: colors.danger),
              onPressed: onDelete,
            ),
          ],
        ),
    };
  }
}

/// 40–44px circular button on the secondary surface — the design's standard
/// icon affordance for back, search, filter, bell and "+".
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 44,
    this.iconSize = 20,
    this.gradient = false,
    this.badge = false,
    this.glass = false,
  });

  /// Frosted fill for buttons sitting on artwork (Home's aurora): the glow
  /// shows through instead of a solid disc covering it.
  final bool glass;

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;

  /// Fills the circle with the brand gradient (used for "+" affordances).
  final bool gradient;

  /// Small gold dot in the top-right corner (unread notifications).
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Tappable(
      label: label,
      onTap: onTap,
      radius: size / 2,
      // The visual circle can be 40–44; the hit box is always at least 48.
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: gradient
                  ? colors.primary
                  : glass
                      ? colors.surface
                          .withValues(alpha: colors.isDark ? 0.32 : 0.6)
                      : colors.surfaceVariant,
              border: gradient
                  ? null
                  : Border.all(
                      color: glass && colors.isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : colors.border),
            ),
            child: Icon(
              icon,
              size: iconSize,
              color: gradient ? Colors.white : colors.textPrimary,
            ),
          ),
          if (badge)
            Positioned(
              top: size * 0.22,
              right: size * 0.24,
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.gold,
                  border: Border.all(color: colors.surfaceVariant, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
