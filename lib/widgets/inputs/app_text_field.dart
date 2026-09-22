import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Design text field: 13/600 label above, surface box (r10, 1px border, 1.5px
/// primary on focus), leading icon that turns primary on focus.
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

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: BorderSide(color: c, width: w),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
        const SizedBox(height: 7),
        TextField(
          controller: widget.controller,
          focusNode: _focus,
          obscureText: _obscured,
          enabled: widget.enabled,
          readOnly: widget.readOnly,
          keyboardType: widget.keyboardType,
          maxLines: widget.maxLines,
          autofocus: widget.autofocus,
          onChanged: widget.onChanged,
          onTap: widget.onTap,
          style: AppTypography.bodyLarge.copyWith(fontSize: 15, color: colors.textPrimary),
          decoration: InputDecoration(
            hintText: widget.hint,
            hintStyle: AppTypography.bodyLarge.copyWith(fontSize: 15, color: colors.textSecondary),
            filled: true,
            fillColor: colors.surface,
            prefixIcon: widget.prefixIcon != null
                ? Icon(widget.prefixIcon, color: focused ? colors.primary : colors.textDisabled, size: 19)
                : null,
            suffixIcon: widget.showObscureToggle
                ? IconButton(
                    icon: Icon(
                      _obscured ? Symbols.visibility_off_rounded : Symbols.visibility_rounded,
                      color: colors.textSecondary,
                      size: 19,
                    ),
                    onPressed: () => setState(() => _obscured = !_obscured),
                  )
                : null,
            contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
            border: border(colors.borderStrong),
            enabledBorder: border(hasError ? colors.danger : colors.borderStrong),
            disabledBorder: border(colors.border),
            focusedBorder: border(hasError ? colors.danger : colors.primary, 1.5),
          ),
        ),
        if (widget.errorText != null || widget.helperText != null) ...[
          const SizedBox(height: 4),
          Text(
            widget.errorText ?? widget.helperText!,
            style: AppTypography.bodySmall.copyWith(color: hasError ? colors.danger : colors.textSecondary),
          ),
        ],
      ],
    );
  }
}
