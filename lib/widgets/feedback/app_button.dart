import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../app_animations.dart';
import 'tappable.dart';

enum AppButtonVariant { primary, secondary, outline, text, destructive, google }

enum AppButtonSize { large, medium }

/// Buttons from the design: solid brand-purple primary (h56, r16), tonal
/// secondary, hairline outline, and a muted-red destructive that never uses a
/// solid alarm fill. `medium` is h48 / r14.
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
    this.autofocus = false,
    this.trailingArrow = false,
  });

  /// A round → badge pinned to the right end (the add sheet's Save).
  final bool trailingArrow;

  final String label;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final bool loading;
  final VoidCallback? onPressed;
  final bool expand;

  /// Greyed-out look that still accepts taps (e.g. Save with an empty amount).
  final bool muted;

  /// Takes keyboard focus on first build (the safe button of a destructive
  /// confirm).
  final bool autofocus;

  double get _height => size == AppButtonSize.large ? 56 : 48;
  double get _radius =>
      size == AppButtonSize.large ? AppRadius.button : AppRadius.sm + 2;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final disabled = onPressed == null || loading;
    final isPrimary = variant == AppButtonVariant.primary;
    final off = (onPressed == null && !loading) || muted;

    final (Color bg, Color fg, BoxBorder? border) = switch (variant) {
      AppButtonVariant.primary => (Colors.transparent, Colors.white, null),
      AppButtonVariant.secondary => (
          colors.surfaceVariant,
          colors.textPrimary,
          null
        ),
      AppButtonVariant.outline => (
          Colors.transparent,
          colors.textPrimary,
          Border.all(color: colors.border)
        ),
      AppButtonVariant.text => (Colors.transparent, colors.lavender, null),
      // Muted red: an 18% wash with a 35% border, per the delete sheet.
      AppButtonVariant.destructive => (
          colors.danger.withValues(alpha: 0.18),
          colors.danger,
          Border.all(color: colors.danger.withValues(alpha: 0.35))
        ),
      AppButtonVariant.google => (
          Colors.transparent,
          colors.textPrimary,
          Border.all(color: colors.border)
        ),
    };

    final radius = BorderRadius.circular(_radius);
    // A primary button that is off sits on a neutral fill, where white would
    // vanish in light mode.
    final labelColor = !off
        ? fg
        : isPrimary
            ? colors.textSecondary
            : fg.withValues(alpha: 0.5);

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
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyLarge.copyWith(
                    color: labelColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );

    return Semantics(
      button: true,
      enabled: !disabled,
      label: loading ? '$label, loading' : label,
      onTap: disabled ? null : onPressed,
      excludeSemantics: true,
      child: PressScale(
        enabled: !disabled,
        child: Opacity(
          opacity: onPressed == null && !loading && isPrimary ? 0.8 : 1,
          child: _FocusRing(
            radius: radius,
            child: SizedBox(
              width: expand ? double.infinity : null,
              height: _height,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: isPrimary
                      ? (off ? colors.surfaceVariant : colors.primary)
                      : bg,
                  borderRadius: radius,
                  border: border,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    autofocus: autofocus,
                    borderRadius: radius,
                    onTap: disabled ? null : onPressed,
                    // A new label (Next → Save) or the spinner cross-fades in
                    // place, so the button reads as one control changing state
                    // (Family's Continue → Confirm, its button → spinner).
                    child: AnimatedSwitcher(
                      duration: AppMotion.of(context, AppMotion.fast),
                      switchInCurve: AppMotion.standard,
                      switchOutCurve: AppMotion.standard,
                      child: Padding(
                        key: ValueKey(loading ? const Object() : label),
                        padding: expand
                            ? const EdgeInsets.symmetric(
                                horizontal: AppSpacing.lg)
                            : const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xxl),
                        child: trailingArrow && !loading
                            ? Row(
                                children: [
                                  // Mirrors the badge so the label stays centred.
                                  const SizedBox(width: 36),
                                  Expanded(child: Center(child: child)),
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: labelColor.withValues(alpha: 0.2),
                                    ),
                                    child: Icon(Symbols.arrow_forward_rounded,
                                        size: 20, color: labelColor),
                                  ),
                                ],
                              )
                            : Center(child: child),
                      ),
                    ),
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

/// [AppColors.ring] just outside [child] while keyboard focus is inside it:
/// the theme's focus tint is invisible on the purple fill.
class _FocusRing extends StatefulWidget {
  const _FocusRing({required this.radius, required this.child});

  final BorderRadius radius;
  final Widget child;

  @override
  State<_FocusRing> createState() => _FocusRingState();
}

class _FocusRingState extends State<_FocusRing> {
  bool _on = false;

  @override
  Widget build(BuildContext context) => Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (f) => setState(() => _on = f &&
            FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: widget.radius,
            border: _on
                ? Border.all(
                    color: context.colors.ring,
                    width: 2,
                    strokeAlign: BorderSide.strokeAlignOutside)
                : null,
          ),
          child: widget.child,
        ),
      );
}

class _GoogleDot extends StatelessWidget {
  const _GoogleDot();

  // Drawn rather than a PNG: the old asset carried a white square that showed
  // on the dark button.
  @override
  Widget build(BuildContext context) =>
      const CustomPaint(size: Size.square(22), painter: _GoogleGPainter());
}

/// The four-colour Google "G" on a transparent ground.
class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  static const _blue = Color(0xFF4285F4);
  static const _green = Color(0xFF34A853);
  static const _yellow = Color(0xFFFBBC05);
  static const _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final stroke = s * 0.2;
    final ring = Rect.fromCircle(
        center: size.center(Offset.zero), radius: (s - stroke) / 2);
    Paint arc(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    double deg(double d) => d * 3.141592653589793 / 180;

    // Clockwise from 3 o'clock; the gap is the G's opening at the top right.
    canvas.drawArc(ring, deg(0), deg(45), false, arc(_blue));
    canvas.drawArc(ring, deg(45), deg(110), false, arc(_green));
    canvas.drawArc(ring, deg(155), deg(55), false, arc(_yellow));
    canvas.drawArc(ring, deg(210), deg(105), false, arc(_red));
    // The crossbar, from the centre out to the ring's outer edge.
    canvas.drawRect(
      Rect.fromLTRB(s / 2, s / 2 - stroke / 2, s, s / 2 + stroke / 2),
      Paint()..color = _blue,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Small tonal pill action ("+ Add", "Record payment", "Edit"). Sits on a card,
/// so it uses the secondary surface with a hairline rather than a brand fill.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    this.onPressed,
    this.padding,
    this.fontSize = 13,
    this.icon,
    this.tone,
  });

  final String label;
  final VoidCallback? onPressed;
  final EdgeInsetsGeometry? padding;
  final double fontSize;
  final IconData? icon;

  /// Overrides the label/icon colour (used for gold milestone chips).
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ink = tone ?? colors.textPrimary;
    return Tappable(
      label: label,
      onTap: onPressed,
      radius: AppRadius.full,
      child: Container(
        padding:
            padding ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: colors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: fontSize + 3, color: ink),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: AppTypography.labelMedium.copyWith(
                color: ink,
                fontSize: fontSize,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
