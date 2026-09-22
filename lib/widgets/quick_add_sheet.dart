import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import 'layout/app_bottom_sheet.dart';
import 'package:material_symbols_icons/symbols.dart';

/// "What do you want to add?" sheet opened by the nav "+" button.
Future<void> showQuickAddSheet(BuildContext context) {
  final nav = Navigator.of(context);
  return showAppBottomSheet<void>(
    context,
    title: 'What do you want to add?',
    child: Builder(builder: (ctx) {
      final colors = ctx.colors;
      final customCats = ctx.read<CategoryProvider>().customCategories;
      final counts = <String, int>{};
      for (final tx in ctx.read<TransactionProvider>().transactions) {
        if (tx.type == 'expense') counts[tx.category] = (counts[tx.category] ?? 0) + 1;
      }
      final top = (counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!))).take(6).toList();

      Widget bigTile(String label, IconData icon, Color color, Color tint, String route) => Expanded(
            child: Material(
              color: tint,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  Navigator.pop(ctx);
                  nav.pushNamed(route);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, size: 30, color: color),
                      const SizedBox(height: 12),
                      Text(label, style: AppTypography.labelLarge.copyWith(fontWeight: FontWeight.w700, color: color)),
                    ],
                  ),
                ),
              ),
            ),
          );

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              bigTile('Add Expense', Symbols.remove_circle_rounded, colors.expense, colors.expenseTint, '/add_expense'),
              const SizedBox(width: 12),
              bigTile('Add Income', Symbols.add_circle_rounded, colors.income, colors.incomeTint, '/add_income'),
            ],
          ),
          if (top.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text('MOST USED', style: AppTypography.labelSmall.copyWith(color: colors.textSecondary)),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final cat in top)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Builder(builder: (_) {
                        final color = getCategoryColor(cat, customCats);
                        return Material(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () {
                              Navigator.pop(ctx);
                              nav.pushNamed('/add_expense', arguments: cat);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              child: Row(
                                children: [
                                  Icon(getCategoryIconByName(cat, customCats), size: 18, color: color),
                                  const SizedBox(width: 7),
                                  Text(cat, style: AppTypography.labelMedium.copyWith(color: color, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                ],
              ),
            ),
          ],
        ],
      );
    }),
  );
}
