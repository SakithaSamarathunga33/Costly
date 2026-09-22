import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Round gradient "add" button used by list screens (goals, debts). Announces
/// [label] to screen readers and has a 56dp tap target.
class AppFab extends StatelessWidget {
  const AppFab({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: colors.gradient,
            boxShadow: AppShadows.floating(Theme.of(context).brightness),
          ),
          child: const Icon(Symbols.add_rounded, color: Colors.white, size: 28),
        ),
      ),
    );
  }
}
