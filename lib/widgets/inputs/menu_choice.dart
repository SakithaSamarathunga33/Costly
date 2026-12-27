import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';

/// One choice in a pill's popup menu (month, period, This / Last Month): the
/// label, plus a lavender check and the selected state on the current one,
/// so the open menu shows what is picked. The menu's look comes from
/// `AppTheme`'s `popupMenuTheme`.
PopupMenuItem<T> menuChoice<T>(BuildContext context,
    {required T value, required String label, required bool selected}) {
  final colors = context.colors;
  return PopupMenuItem<T>(
    value: value,
    child: Semantics(
      selected: selected,
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: selected
                    ? TextStyle(
                        fontWeight: FontWeight.w600, color: colors.textPrimary)
                    : null),
          ),
          if (selected) ...[
            const SizedBox(width: 12),
            Icon(Symbols.check_rounded, size: 20, color: colors.lavender),
          ],
        ],
      ),
    ),
  );
}
