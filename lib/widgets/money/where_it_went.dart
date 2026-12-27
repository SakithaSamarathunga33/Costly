import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import '../../utils/moon_budget.dart';
import '../layout/section_header.dart';
import 'money_text.dart';

/// Spending (or income) as one bar split by category: the top three and the
/// rest. Decorative: the rows by it carry the names and amounts.
class CategoryBar extends StatelessWidget {
  const CategoryBar({
    super.key,
    required this.parts,
    required this.customCategories,
    this.height = 14,
  });

  /// Biggest first.
  final List<(String, double)> parts;
  final List<Map<String, dynamic>> customCategories;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shown = topParts(parts);
    final total = shown.fold(0.0, (s, p) => s + p.$2);
    if (total <= 0) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.full),
        child: SizedBox(
          height: height,
          child: Row(children: [
            for (final (i, p) in shown.indexed) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                // At least a sliver, so a small category still shows.
                flex: (p.$2 / total * 1000).round().clamp(15, 1000),
                child: ColoredBox(
                    color: _tone(colors, p.$1, customCategories),
                    child: const SizedBox.expand()),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Null is "The rest".
Color _tone(
        AppColors colors, String? name, List<Map<String, dynamic>> custom) =>
    name == null
        ? colors.textSecondary
        : colors.categoryTone(getCategoryColor(name, custom));

/// Home's "Where it went": this month's spending as one bar split by category,
/// with a legend.
class WhereItWent extends StatelessWidget {
  const WhereItWent({
    super.key,
    required this.parts,
    required this.currencySymbol,
    required this.customCategories,
    required this.hidden,
    required this.onSeeAll,
  });

  /// Spending per category, biggest first; adds up to more than zero.
  final List<(String, double)> parts;
  final String currencySymbol;
  final List<Map<String, dynamic>> customCategories;
  final bool hidden;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shown = topParts(parts);
    final large = MediaQuery.textScalerOf(context).scale(16) / 16 > 1.3;

    Widget entry((String?, double) p) => MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _tone(colors, p.$1, customCategories)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(p.$1 ?? 'The rest',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall
                        .copyWith(color: colors.textPrimary)),
              ),
              const SizedBox(width: 6),
              Text(
                  hidden
                      ? '$currencySymbol ••••'
                      : AppMoneyFormat.currency(currencySymbol, p.$2,
                          decimalDigits: 0),
                  style: AppTypography.bodySmall.copyWith(
                      color: colors.textSecondary,
                      fontFeatures: AppTypography.tabular)),
            ]),
          ),
        );

    final half = (shown.length / 2).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          label: 'Where it went',
          trailingText: 'See all →',
          onTrailingTap: onSeeAll,
        ),
        const SizedBox(height: 10),
        CategoryBar(parts: parts, customCategories: customCategories),
        const SizedBox(height: 12),
        if (large || shown.length == 1)
          for (final p in shown) entry(p)
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                  child: Column(
                      children: [for (final p in shown.take(half)) entry(p)])),
              const SizedBox(width: 20),
              Expanded(
                  child: Column(
                      children: [for (final p in shown.skip(half)) entry(p)])),
            ],
          ),
      ],
    );
  }
}
