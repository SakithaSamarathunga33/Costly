import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'app_top_bar.dart';

/// The short Aurora header of a pushed screen (Budget, Goals, Debts,
/// Wallets…): a frosted back button and actions, the title, then either a
/// one-line [subtitle] or the screen's key [figure] ("Rs 82,400 left").
/// `AppScaffold(aurora: …)` puts it in an `AuroraHero` above the scrolling
/// sheet. On the aurora, secondary text is foreground at 75%, which holds AA
/// where `textSecondary` does not.
class AuroraPageHeader extends StatelessWidget {
  const AuroraPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.figure,
    this.figureCaption,
    this.actions = const [],
    this.onBack,
    this.showBack = true,
  });

  final String title;
  final String? subtitle;

  /// Money or a count in Geist, e.g. "Rs 82,400", with an optional
  /// [figureCaption] after it ("left", "saved", "/ month").
  final String? figure;
  final String? figureCaption;

  /// Frosted circle buttons (`CircleIconButton(glass: true)`) on the right.
  final List<Widget> actions;
  final VoidCallback? onBack;

  /// False for a screen that is a tab rather than a pushed page.
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final soft = colors.textPrimary.withValues(alpha: 0.75);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showBack)
                CircleIconButton(
                  icon: Symbols.arrow_back_rounded,
                  label: 'Back',
                  glass: true,
                  onTap: onBack ?? () => Navigator.of(context).maybePop(),
                ),
              const Spacer(),
              for (final (i, a) in actions.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                a,
              ],
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  AppTypography.screenTitle.copyWith(color: colors.textPrimary),
            ),
          ),
          if (figure != null) ...[
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(children: [
                TextSpan(
                  text: figure,
                  style: AppTypography.moneyStyle(MoneySize.headline)
                      .copyWith(color: colors.textPrimary),
                ),
                if (figureCaption != null)
                  TextSpan(
                    text: ' $figureCaption',
                    style: AppTypography.titleMedium
                        .copyWith(color: soft, fontWeight: FontWeight.w500),
                  ),
              ]),
            ),
          ] else if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: AppTypography.bodyMedium.copyWith(color: soft),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
