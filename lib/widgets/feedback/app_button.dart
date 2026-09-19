import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

enum AppButtonVariant { primary, secondary, outline, text, destructive, google }
enum AppButtonSize { large, medium }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.large,
    this.icon,
    this.loading = false,
    this.onPressed,
    this.expand = true,
  });

  final String label;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final bool loading;
  final VoidCallback? onPressed;
  final bool expand;

  double get _height => size == AppButtonSize.large ? 56 : 48;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final disabled = onPressed == null || loading;

    final (Color bg, Color fg, BoxBorder? border) = switch (variant) {
      AppButtonVariant.primary => (colors.primary, colors.onPrimary, null),
      AppButtonVariant.secondary => (colors.primaryContainer, colors.primary, null),
      AppButtonVariant.outline => (Colors.transparent, colors.primary, Border.all(color: colors.border)),
      AppButtonVariant.text => (Colors.transparent, colors.primary, null),
      AppButtonVariant.destructive => (colors.danger, Colors.white, null),
      AppButtonVariant.google => (colors.surface, colors.textPrimary, Border.all(color: colors.border)),
    };

    final labelColor = onPressed == null ? fg.withValues(alpha: 0.5) : fg;

    final child = loading
        ? SizedBox(
            width: 20, height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4, valueColor: AlwaysStoppedAnimation(fg)),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, color: labelColor, size: 20), const SizedBox(width: AppSpacing.sm)],
              Text(label, style: AppTypography.labelLarge.copyWith(color: labelColor)),
            ],
          );

    return SizedBox(
      width: expand ? double.infinity : null,
      height: _height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: disabled ? bg.withValues(alpha: 0.5) : bg,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: border,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.full),
            onTap: disabled ? null : onPressed,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
