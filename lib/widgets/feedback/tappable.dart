import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Smallest hit area (dp) for any control.
const double kMinTapTarget = 48;

/// The one accessible tap target: replaces `Semantics(excludeSemantics) +
/// GestureDetector`, which hid the control's activation from assistive tech.
///
/// * Semantics node carries `onTap` / `onLongPress` (screen readers, switch
///   access and `SemanticsAction.tap` work), plus optional [customActions].
/// * Focusable with a visible ring, Enter / Space activate, pointer cursor.
/// * The hit area is at least [minSize] square; the visual child may be smaller.
class Tappable extends StatefulWidget {
  const Tappable({
    super.key,
    required this.child,
    required this.onTap,
    this.label,
    this.onLongPress,
    this.selected,
    this.checked,
    this.minSize = kMinTapTarget,
    this.radius = AppRadius.md,
    this.customActions,
    this.onTapDown,
    this.onTapUp,
    this.onTapCancel,
    this.focusNode,
    this.autofocus = false,
  });

  final Widget child;
  final VoidCallback? onTap;

  /// Accessible name. Null lets the child's own text name the control.
  final String? label;
  final VoidCallback? onLongPress;
  final bool? selected;

  /// Checkbox-style state, announced as checked / unchecked.
  final bool? checked;
  final double minSize;
  final double radius;
  final Map<CustomSemanticsAction, VoidCallback>? customActions;
  final GestureTapDownCallback? onTapDown;
  final GestureTapUpCallback? onTapUp;
  final VoidCallback? onTapCancel;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final enabled = widget.onTap != null;
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: widget.selected,
      checked: widget.checked,
      label: widget.label,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      customSemanticsActions: widget.customActions,
      excludeSemantics: widget.label != null,
      child: FocusableActionDetector(
        enabled: enabled,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onTapDown: widget.onTapDown,
          onTapUp: widget.onTapUp,
          onTapCancel: widget.onTapCancel,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                minWidth: widget.minSize, minHeight: widget.minSize),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.radius),
                border:
                    _focused ? Border.all(color: colors.ring, width: 2) : null,
              ),
              // A parent that fixes the width (Expanded, a stretched Column)
              // still gets a full-width child, not one shrunk to its content.
              child: LayoutBuilder(
                builder: (context, c) => Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: c.hasTightWidth
                      ? SizedBox(width: c.maxWidth, child: widget.child)
                      : widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
