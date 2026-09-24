import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'package:material_symbols_icons/symbols.dart';

OverlayEntry? _currentToast;

enum ToastKind { success, warning, info, error }

void showTopToast(
  BuildContext context,
  String message, {
  bool isError = false,
  ToastKind? kind,
  FutureOr<void> Function()? onUndo,
}) =>
    _show(Overlay.of(context), message,
        kind: kind ?? (isError ? ToastKind.error : ToastKind.success),
        onUndo: onUndo);

// Takes the overlay rather than a context: a failed undo reports back after
// the screen that showed the toast may already be gone (edit sheet popped).
void _show(
  OverlayState overlay,
  String message, {
  required ToastKind kind,
  FutureOr<void> Function()? onUndo,
}) {
  _currentToast?.remove();
  _currentToast = null;

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _TopToastWidget(
      message: message,
      kind: kind,
      onUndo: onUndo == null
          ? null
          : () async {
              try {
                await onUndo();
              } catch (e) {
                if (overlay.mounted) {
                  _show(overlay,
                      e.toString().replaceFirst('Exception: ', ''),
                      kind: ToastKind.error);
                }
              }
            },
      // Undo needs longer than a plain acknowledgement to be reachable.
      visibleFor: Duration(seconds: onUndo == null ? 3 : 5),
      onDismissed: () {
        // Only this toast: a newer one (the undo error) may have replaced it.
        if (_currentToast != entry) return;
        entry.remove();
        _currentToast = null;
      },
    ),
  );
  _currentToast = entry;
  overlay.insert(entry);
}

class _TopToastWidget extends StatefulWidget {
  final String message;
  final ToastKind kind;
  final VoidCallback? onUndo;
  final Duration visibleFor;
  final VoidCallback onDismissed;

  const _TopToastWidget({
    required this.message,
    required this.kind,
    required this.onUndo,
    required this.visibleFor,
    required this.onDismissed,
  });

  @override
  State<_TopToastWidget> createState() => _TopToastWidgetState();
}

class _TopToastWidgetState extends State<_TopToastWidget>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _fadeAnim = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

    _controller.forward();

    Future.delayed(widget.visibleFor, () {
      if (mounted) {
        _controller.reverse().then((_) => widget.onDismissed());
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Surface card with a tinted glyph rather than a solid colour block: a
    // filled green or amber bar cannot keep 4.5:1 text contrast in both themes.
    final (tint, icon) = switch (widget.kind) {
      ToastKind.success => (colors.income, Symbols.check_circle_rounded),
      ToastKind.warning => (colors.gold, Symbols.warning_rounded),
      ToastKind.info => (colors.info, Symbols.info_rounded),
      ToastKind.error => (colors.danger, Symbols.error_rounded),
    };
    final topPadding = MediaQuery.of(context).padding.top;

    return Positioned(
      top: topPadding + 10,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: _slideAnim,
        child: FadeTransition(
          opacity: _fadeAnim,
          child: Material(
            type: MaterialType.transparency,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _controller.reverse().then((_) => widget.onDismissed()),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: colors.border),
                  boxShadow: AppShadows.floating(colors),
                ),
                child: Row(
                  children: [
                    Icon(icon, color: tint, size: 21),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        widget.message,
                        style: AppTypography.labelMedium.copyWith(color: colors.textPrimary, fontWeight: FontWeight.w500),
                      ),
                    ),
                    if (widget.onUndo != null)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          widget.onUndo!();
                          _controller.reverse().then((_) => widget.onDismissed());
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(left: 12, top: 8, bottom: 8),
                          child: Text(
                            'UNDO',
                            style: AppTypography.labelSmall.copyWith(color: colors.lavender, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.4),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
