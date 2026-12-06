import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';

/// Design toggle: primary track when on, border-coloured when off, white knob.
/// A switch for assistive tech (name + on/off), focusable with a visible ring,
/// and Enter / Space flip it.
class AppSwitch extends StatefulWidget {
  const AppSwitch(
      {super.key,
      required this.value,
      required this.onChanged,
      this.label,
      this.width = 46,
      this.height = 27});

  final bool value;
  final ValueChanged<bool>? onChanged;

  /// Accessible name. Null only when a parent `MergeSemantics` row names it.
  final String? label;
  final double width;
  final double height;

  @override
  State<AppSwitch> createState() => _AppSwitchState();
}

class _AppSwitchState extends State<AppSwitch> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final value = widget.value;
    final width = widget.width;
    final height = widget.height;
    final knob = height - 6;
    final onChanged = widget.onChanged;
    final toggle = onChanged == null ? null : () => onChanged(!value);
    return Semantics(
      container: true,
      toggled: value,
      enabled: toggle != null,
      label: widget.label,
      onTap: toggle,
      child: FocusableActionDetector(
        enabled: toggle != null,
        mouseCursor:
            toggle != null ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            toggle?.call();
            return null;
          }),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: toggle,
          child: SizedBox(
            width: width + 4,
            height: 48,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: width,
                height: height,
                padding: const EdgeInsets.all(3),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: value ? colors.primary : colors.border,
                  borderRadius: BorderRadius.circular(999),
                  border: _focused
                      ? Border.all(color: colors.ring, width: 2)
                      : null,
                ),
                child: Container(
                  width: knob,
                  height: knob,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: Color(0x40000000),
                          blurRadius: 3,
                          offset: Offset(0, 1))
                    ],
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
