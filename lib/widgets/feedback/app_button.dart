import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

enum AppButtonVariant { primary, secondary, outline, text, destructive, google }

enum AppButtonSize { large, medium }

/// Buttons per the design: gradient primary (r16, h56), outline (1.5px border),
/// destructive (danger fill). `medium` is h48 / r14.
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
    this.muted = false,
  });

  final String label;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final bool loading;
  final VoidCallback? onPressed;
  final bool expand;

  /// Greyed-out look that still accepts taps (e.g. Save with an empty amount).
  final bool muted;

  double get _height => size == AppButtonSize.large ? 56 : 48;
  double get _radius => size == AppButtonSize.large ? 16 : 14;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final brightness = Theme.of(context).brightness;
    final disabled = onPressed == null || loading;
    final isPrimary = variant == AppButtonVariant.primary;

    final (Color bg, Color fg, BoxBorder? border) = switch (variant) {
      AppButtonVariant.primary => (colors.primary, Colors.white, null),
      AppButtonVariant.secondary => (
          colors.primaryContainer,
          colors.primary,
          null
        ),
      AppButtonVariant.outline => (
          Colors.transparent,
          colors.textPrimary,
          Border.all(color: colors.borderStrong, width: 1.5)
        ),
      AppButtonVariant.text => (Colors.transparent, colors.primary, null),
      AppButtonVariant.destructive => (colors.danger, colors.onPrimary, null),
      AppButtonVariant.google => (
          Colors.transparent,
          colors.textPrimary,
          Border.all(color: colors.borderStrong, width: 1.5)
        ),
    };

    final radius = BorderRadius.circular(_radius);
    final off = (onPressed == null && !loading) || muted;
    final labelColor =
        off && !isPrimary && variant != AppButtonVariant.destructive
            ? fg.withValues(alpha: 0.5)
            : fg;

    final child = loading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
                strokeWidth: 2.4, valueColor: AlwaysStoppedAnimation(fg)),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (variant == AppButtonVariant.google) ...[
                const _GoogleDot(),
                const SizedBox(width: 10),
              ] else if (icon != null) ...[
                Icon(icon, color: labelColor, size: 20),
                const SizedBox(width: 9),
              ],
              Text(label,
                  style: AppTypography.labelLarge.copyWith(
                      color: labelColor, fontWeight: FontWeight.w700)),
            ],
          );

    return Semantics(
        button: true,
        enabled: !disabled,
        label: loading ? '$label, loading' : label,
        excludeSemantics: true,
        child: Opacity(
          opacity: onPressed == null &&
                  !loading &&
                  (isPrimary || variant == AppButtonVariant.destructive)
              ? 0.55
              : 1,
          child: SizedBox(
            width: expand ? double.infinity : null,
            height: _height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: isPrimary ? (off ? colors.textDisabled : null) : bg,
                gradient: isPrimary && !off ? colors.gradient : null,
                borderRadius: radius,
                border: border,
                boxShadow: isPrimary && !off && size == AppButtonSize.large
                    ? AppShadows.floating(brightness)
                    : null,
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: radius,
                  onTap: disabled ? null : onPressed,
                  child: Padding(
                    padding: expand
                        ? EdgeInsets.zero
                        : const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xxl),
                    child: Center(child: child),
                  ),
                ),
              ),
            ),
          ),
        ));
  }
}

class _GoogleDot extends StatelessWidget {
  const _GoogleDot();

  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/images/glogo.png', width: 22, height: 22);
}

/// Small tinted pill action ("+ Add", "Record Payment", "Edit Profile").
class PillButton extends StatelessWidget {
  const PillButton({super.key, required this.label, this.onPressed, this.padding, this.fontSize = 12});

  final String label;
  final VoidCallback? onPressed;
  final EdgeInsetsGeometry? padding;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // The pill keeps its compact look; the surrounding 48dp-tall box is tappable too.
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Center(
            widthFactor: 1,
            child: Material(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.full),
                onTap: onPressed,
                child: Padding(
                  padding: padding ?? const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                  child: Text(
                    label,
                    style: AppTypography.labelMedium.copyWith(color: colors.primary, fontSize: fontSize, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
