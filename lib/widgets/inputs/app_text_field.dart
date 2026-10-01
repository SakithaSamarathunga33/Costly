import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// Longest text a single-line / multi-line field accepts. Kept under the
/// limits in `firestore.rules` so a legitimate write is never rejected.
const kMaxSingleLine = 100;
const kMaxMultiLine = 500;

/// Filled field from the login screen: a 64px r18 box on the secondary surface
/// with the label stacked above the value inside it. On focus the border turns
/// to the ring colour, a 4px purple glow appears and the label goes lavender.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.prefixIcon,
    this.obscureText = false,
    this.showObscureToggle = false,
    this.helperText,
    this.errorText,
    this.enabled = true,
    this.readOnly = false,
    this.keyboardType,
    this.maxLines = 1,
    this.onChanged,
    this.onTap,
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final IconData? prefixIcon;
  final bool obscureText;
  final bool showObscureToggle;
  final String? helperText;
  final String? errorText;
  final bool enabled;
  final bool readOnly;
  final TextInputType? keyboardType;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _obscured = widget.obscureText;
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasError = widget.errorText != null;
    final focused = _focus.hasFocus;
    final multiline = widget.maxLines > 1;

    final borderColor = hasError
        ? colors.danger
        : focused
            ? colors.ring
            : colors.border;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.normal),
          curve: AppMotion.standard,
          padding: EdgeInsets.fromLTRB(
              16, multiline ? 12 : 10, widget.showObscureToggle ? 8 : 16, 10),
          constraints: BoxConstraints(minHeight: multiline ? 0 : 64),
          decoration: BoxDecoration(
            color: widget.enabled
                ? (focused
                    ? Color.lerp(colors.surfaceVariant, colors.surface, 0.35)
                    : colors.surfaceVariant)
                : colors.surfaceVariant.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: borderColor),
            boxShadow: focused && !hasError
                ? [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.28),
                      blurRadius: 0,
                      spreadRadius: 4,
                    ),
                  ]
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (widget.prefixIcon != null) ...[
                Icon(widget.prefixIcon,
                    size: 19,
                    color: focused ? colors.lavender : colors.textSecondary),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: AppMotion.of(context, AppMotion.normal),
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: hasError
                            ? colors.danger
                            : focused
                                ? colors.lavender
                                : colors.textSecondary,
                      ),
                      child: Text(widget.label),
                    ),
                    const SizedBox(height: 3),
                    TextField(
                      controller: widget.controller,
                      focusNode: _focus,
                      obscureText: _obscured,
                      enabled: widget.enabled,
                      readOnly: widget.readOnly,
                      keyboardType: widget.keyboardType,
                      maxLines: widget.maxLines,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(
                            multiline ? kMaxMultiLine : kMaxSingleLine),
                      ],
                      autofocus: widget.autofocus,
                      onChanged: widget.onChanged,
                      onTap: widget.onTap,
                      textInputAction: widget.textInputAction,
                      onSubmitted: widget.onSubmitted,
                      cursorColor: colors.lavender,
                      style: AppTypography.bodyLarge.copyWith(
                          fontWeight: FontWeight.w400,
                          color: colors.textPrimary),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: widget.hint,
                        hintStyle: AppTypography.bodyLarge.copyWith(
                            fontWeight: FontWeight.w400,
                            color: colors.textDisabled),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.showObscureToggle)
                IconButton(
                  tooltip: _obscured ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscured
                        ? Symbols.visibility_off_rounded
                        : Symbols.visibility_rounded,
                    color: colors.textSecondary,
                    size: 20,
                  ),
                  onPressed: () => setState(() => _obscured = !_obscured),
                ),
            ],
          ),
        ),
        if (widget.errorText != null || widget.helperText != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Text(
              widget.errorText ?? widget.helperText!,
              style: AppTypography.bodySmall.copyWith(
                  color: hasError ? colors.danger : colors.textSecondary),
            ),
          ),
        ],
      ],
    );
  }
}
