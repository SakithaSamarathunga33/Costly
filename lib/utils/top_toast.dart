import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'package:material_symbols_icons/symbols.dart';

OverlayEntry? _currentToast;

enum ToastKind { success, warning, info, error }

void showTopToast(
  BuildContext context,
  String message, {
  bool isError = false,
  ToastKind? kind,
  VoidCallback? onUndo,
}) {
  _currentToast?.remove();
  _currentToast = null;

  final overlay = Overlay.of(context);
  final entry = OverlayEntry(
    builder: (ctx) => _TopToastWidget(
      message: message,
      kind: kind ?? (isError ? ToastKind.error : ToastKind.success),
      onUndo: onUndo,
      onDismissed: () {
        _currentToast?.remove();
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
  final VoidCallback onDismissed;

  const _TopToastWidget({
    required this.message,
    required this.kind,
    required this.onUndo,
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

    Future.delayed(const Duration(seconds: 3), () {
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
    final (bgColor, icon) = switch (widget.kind) {
      ToastKind.success => (const Color(0xFF16A34A), Symbols.check_circle_rounded),
      ToastKind.warning => (const Color(0xFFB45309), Symbols.warning_rounded),
      ToastKind.info => (const Color(0xFF3B82F6), Symbols.info_rounded),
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
                  color: bgColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1E1B26).withValues(alpha: 0.28),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Icon(icon, color: Colors.white, size: 21),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        widget.message,
                        style: AppTypography.labelMedium.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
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
                            style: AppTypography.labelSmall.copyWith(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.4),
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
