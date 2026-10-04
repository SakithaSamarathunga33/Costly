import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Design toggle: primary track when on, border-coloured when off, white knob.
class AppSwitch extends StatelessWidget {
  const AppSwitch(
      {super.key,
      required this.value,
      required this.onChanged,
      this.width = 46,
      this.height = 27});

  final bool value;
  final ValueChanged<bool>? onChanged;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final knob = height - 6;
    return Semantics(
      toggled: value,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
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
    );
  }
}
