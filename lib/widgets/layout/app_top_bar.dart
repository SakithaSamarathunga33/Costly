import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

enum _Variant { large, standard, selection }

/// Top bars from the design: left-aligned large title (26/700), back-arrow +
/// 19/700 title, and a selection bar (close · "N selected" · Select all · delete).
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar.large({super.key, required this.title, this.actions})
      : _variant = _Variant.large, closeIcon = false, onBack = null, count = null, onClose = null, onSelectAll = null, onDelete = null;

  const AppTopBar.standard({super.key, required this.title, this.onBack, this.actions, this.closeIcon = false})
      : _variant = _Variant.standard, count = null, onClose = null, onSelectAll = null, onDelete = null;

  const AppTopBar.selection({
    super.key,
    required this.count,
    required this.onClose,
    required this.onSelectAll,
    required this.onDelete,
  })  : _variant = _Variant.selection, closeIcon = false, title = null, onBack = null, actions = null;

  final _Variant _variant;
  final String? title;
  final VoidCallback? onBack;
  final bool closeIcon;
  final List<Widget>? actions;
  final int? count;
  final VoidCallback? onClose;
  final VoidCallback? onSelectAll;
  final VoidCallback? onDelete;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  AppBar _bar(AppColors colors, {required Widget title, List<Widget>? actions}) => AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 20,
        title: title,
        actions: [...?actions, const SizedBox(width: 12)],
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return switch (_variant) {
      _Variant.large => _bar(
          colors,
          title: Text(title!, style: AppTypography.titleLarge.copyWith(fontSize: 26, letterSpacing: -0.6, color: colors.textPrimary)),
          actions: actions,
        ),
      _Variant.standard => _bar(
          colors,
          title: Row(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onBack ?? () => Navigator.maybePop(context),
                child: SizedBox(
                  width: 36,
                  height: 44,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Icon(closeIcon ? Icons.close_rounded : Icons.arrow_back_rounded, size: 24, color: colors.textPrimary),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  title!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleLarge.copyWith(fontSize: 19, color: colors.textPrimary),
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
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: SizedBox(
                  width: 36,
                  height: 44,
                  child: Align(alignment: Alignment.centerLeft, child: Icon(Icons.close_rounded, size: 24, color: colors.textPrimary)),
                ),
              ),
              const SizedBox(width: 4),
              Text('$count selected', style: AppTypography.titleLarge.copyWith(fontSize: 17, color: colors.textPrimary)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: onSelectAll,
              child: Text('Select all', style: AppTypography.labelMedium.copyWith(color: colors.primary, fontSize: 12, fontWeight: FontWeight.w700)),
            ),
            IconButton(icon: Icon(Icons.delete_rounded, size: 23, color: colors.danger), onPressed: onDelete),
          ],
        ),
    };
  }
}
