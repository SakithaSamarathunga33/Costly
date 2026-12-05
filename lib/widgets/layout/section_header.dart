import '../feedback/tappable.dart';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Small-caps label. The text stays sentence case ("Total balance") for
/// screen readers and translation; only the drawn glyphs are capitals.
class OverlineText extends StatelessWidget {
  const OverlineText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        label: text,
        excludeSemantics: true,
        child: Text(text.toUpperCase(), style: style),
      );
}

/// Section title: Geist 17/600 in sentence case, primary ink, plus an optional
/// lavender text action on the right ("See all", "Transfer"). Not uppercase
/// with wide tracking: that read as generic next to the aurora hero.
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
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  AppTypography.titleMedium.copyWith(color: colors.textPrimary),
            ),
          ),
        ),
        if (trailingText != null)
          // The detector wraps the whole 44dp box so the small label is easy
          // to hit without making it look like a button.
          Tappable(
            label: trailingText,
            onTap: onTrailingTap,
            minSize: 44,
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
      ],
    );
  }
}
