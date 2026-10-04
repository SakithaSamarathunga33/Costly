import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/feedback/tappable.dart';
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
                  _show(overlay, e.toString().replaceFirst('Exception: ', ''),
                      kind: ToastKind.error);
                }
              }
            },
      // Errors stay until read (8s, or until dismissed); Undo needs longer
      // than a plain acknowledgement to be reachable.
      visibleFor: Duration(
          seconds: kind == ToastKind.error ? 8 : (onUndo == null ? 4 : 6)),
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
    _startTimer();
  }

  Timer? _timer;

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer(widget.visibleFor, _dismiss);
  }

  void _dismiss() {
    if (mounted) _controller.reverse().then((_) => widget.onDismissed());
  }

  @override
  void dispose() {
    _timer?.cancel();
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
            // Touch or hover holds the toast; it restarts when released.
            child: MouseRegion(
              onEnter: (_) => _timer?.cancel(),
              onExit: (_) => _startTimer(),
              child: Listener(
                onPointerDown: (_) => _timer?.cancel(),
                onPointerUp: (_) => _startTimer(),
                onPointerCancel: (_) => _startTimer(),
                child: Semantics(
                  liveRegion: true,
                  container: true,
                  customSemanticsActions: {
                    const CustomSemanticsAction(label: 'Dismiss'): _dismiss,
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _dismiss,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 13),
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
                              style: AppTypography.labelMedium.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w500),
                            ),
                          ),
                          if (widget.onUndo != null)
                            Tappable(
                              label: 'Undo',
                              radius: AppRadius.sm,
                              onTap: () {
                                widget.onUndo!();
                                _dismiss();
                              },
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  'Undo',
                                  style: AppTypography.labelMedium.copyWith(
                                      color: colors.lavender,
                                      fontWeight: FontWeight.w600),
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
          ),
        ),
      ),
    );
  }
}
