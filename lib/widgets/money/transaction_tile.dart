import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'category_icon.dart';
import 'money_text.dart';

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
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: selected ? colors.primaryContainer : colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          boxShadow: selected ? const [] : AppShadows.card(Theme.of(context).brightness),
        ),
        child: Row(
          children: [
            if (selectionMode) ...[
              Checkbox(value: selected, onChanged: (_) => onTap?.call()),
              const SizedBox(width: AppSpacing.xs),
            ],
            CategoryIcon(icon: icon, color: iconColor),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyLarge.copyWith(color: colors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppTypography.bodyMedium.copyWith(color: colors.textSecondary)),
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      children: tags.take(2).map((t) => GestureDetector(
                            onTap: () => onTagTap?.call(t),
                            child: Text('#$t', style: AppTypography.labelMedium.copyWith(color: colors.primary)),
                          )).toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            MoneyText(amount: amount, type: type, size: MoneySize.body, currencySymbol: currencySymbol),
          ],
        ),
      ),
    );
  }
}
