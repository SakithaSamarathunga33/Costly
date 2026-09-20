import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'category_icon.dart';
import 'money_text.dart';

/// Design transaction row: flat, 40px tinted icon, 15/600 title, 12 subtitle
/// with optional #tag chips, 15/700 amount. Selection mode swaps in a checkbox
/// icon and tints the row.
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.type,
    required this.icon,
    required this.iconColor,
    this.currencySymbol = '\$',
    this.tags = const [],
    this.selected = false,
    this.selectionMode = false,
    this.onTap,
    this.onLongPress,
    this.onTagTap,
  });

  final String title;
  final String subtitle;
  final double amount;
  final MoneyType type;
  final IconData icon;
  final Color iconColor;
  final String currencySymbol;
  final List<String> tags;
  final bool selected;
  final bool selectionMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<String>? onTagTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          decoration: BoxDecoration(
            color: selected ? colors.primaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              if (selectionMode) ...[
                Icon(
                  selected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  size: 22,
                  color: selected ? colors.primary : colors.textDisabled,
                ),
                const SizedBox(width: 12),
              ],
              CategoryIcon(icon: icon, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLarge.copyWith(color: colors.textPrimary),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
                          ),
                        ),
                        for (final t in tags.take(2))
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => onTagTap?.call(t),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: colors.surfaceVariant,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '#$t',
                                  style: AppTypography.labelSmall.copyWith(
                                    fontSize: 10,
                                    letterSpacing: 0,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              MoneyText(amount: amount, type: type, size: MoneySize.body, currencySymbol: currencySymbol),
            ],
          ),
        ),
      ),
    );
  }
}
