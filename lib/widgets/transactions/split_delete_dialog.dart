import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../layout/app_bottom_sheet.dart';

enum SplitDeleteChoice { part, bill }

/// Asks whether deleting a split part removes just it or the whole bill.
/// Null when the user cancels.
Future<SplitDeleteChoice?> showSplitDeleteChoice(BuildContext context,
    {required int parts}) {
  return showAppBottomSheet<SplitDeleteChoice>(
    context,
    title: 'Delete split bill?',
    child: Builder(builder: (ctx) {
      final colors = ctx.colors;
      Widget row(IconData icon, String label, SplitDeleteChoice value,
              Color ink) =>
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: () => Navigator.of(ctx).pop(value),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: colors.surfaceVariant,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(icon, size: 17, color: ink),
                ),
                const SizedBox(width: 14),
                // Flexible so a large text scale ellipsises, not overflows.
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLarge
                          .copyWith(fontWeight: FontWeight.w500, color: ink)),
                ),
              ]),
            ),
          );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(Symbols.remove_rounded, 'This part', SplitDeleteChoice.part,
              colors.textPrimary),
          row(Symbols.delete_rounded, 'Whole bill ($parts parts)',
              SplitDeleteChoice.bill, colors.danger),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      );
    }),
  );
}
