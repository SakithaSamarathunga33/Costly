import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

enum _Variant { large, standard, selection }

class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar.large({super.key, required this.title, this.actions})
      : _variant = _Variant.large, onBack = null, count = null, onClose = null, onSelectAll = null, onDelete = null;

  const AppTopBar.standard({super.key, required this.title, this.onBack, this.actions})
      : _variant = _Variant.standard, count = null, onClose = null, onSelectAll = null, onDelete = null;

  const AppTopBar.selection({
    super.key,
    required this.count,
    required this.onClose,
    required this.onSelectAll,
    required this.onDelete,
  })  : _variant = _Variant.selection, title = null, onBack = null, actions = null;

  final _Variant _variant;
  final String? title;
  final VoidCallback? onBack;
  final List<Widget>? actions;
  final int? count;
  final VoidCallback? onClose;
  final VoidCallback? onSelectAll;
  final VoidCallback? onDelete;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return switch (_variant) {
      _Variant.large => AppBar(
          backgroundColor: colors.background,
          elevation: 0,
          title: Text(title!, style: AppTypography.titleLarge.copyWith(color: colors.textPrimary)),
          actions: actions,
        ),
      _Variant.standard => AppBar(
          backgroundColor: colors.background,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: colors.textPrimary),
            onPressed: onBack ?? () => Navigator.maybePop(context),
          ),
          title: Text(title!, style: AppTypography.titleMedium.copyWith(color: colors.textPrimary)),
          centerTitle: true,
          actions: actions,
        ),
      _Variant.selection => AppBar(
          backgroundColor: colors.primaryContainer,
          elevation: 0,
          leading: IconButton(icon: Icon(Icons.close, color: colors.primary), onPressed: onClose),
          title: Text('$count selected', style: AppTypography.titleMedium.copyWith(color: colors.primary)),
          actions: [
            TextButton(onPressed: onSelectAll, child: const Text('Select All')),
            IconButton(icon: Icon(Icons.delete_outline, color: colors.danger), onPressed: onDelete),
          ],
        ),
    };
  }
}
