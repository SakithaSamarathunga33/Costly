import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Section label: 12/600 uppercase with wide tracking, muted, plus an optional
/// lavender text action on the right ("See all", "Edit", "Manage").
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.label,
    this.trailingText,
    this.onTrailingTap,
  });

  final String label;
  final String? trailingText;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  AppTypography.labelSmall.copyWith(color: colors.textSecondary),
            ),
          ),
        ),
        if (trailingText != null)
          // The detector wraps the whole 44dp box so the small label is easy
          // to hit without making it look like a button.
          Semantics(
            button: true,
            label: trailingText,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onTrailingTap,
              behavior: HitTestBehavior.opaque,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
                child: Center(
                  widthFactor: 1,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      trailingText!,
                      style: AppTypography.labelMedium
                          .copyWith(color: colors.lavender),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
