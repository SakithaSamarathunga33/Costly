import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'app_top_bar.dart';

/// The header of a pushed screen (Budget, Goals, Debts, Wallets…) in the sky:
/// a frosted back button and actions, the title, then either a one-line
/// [subtitle] or the screen's one large [figure]. `AppScaffold(aurora: …)`
/// puts it in an `AuroraHero` above the scrolling page. On the sky, secondary
/// text is foreground at 75%, which holds AA where `textSecondary` does not.
class AuroraPageHeader extends StatelessWidget {
  const AuroraPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.figure,
    this.figureLabel,
    this.figureCaption,
    this.figureColor,
    this.room = 1,
    this.gap = 12,
    this.below,
    this.actions = const [],
    this.onBack,
    this.showBack = true,
  });

  final String title;
  final String? subtitle;

  /// Money in Geist, e.g. "Rs 82,400", its currency smaller and dimmer, with
  /// an optional [figureLabel] over it ("Left to spend") and [figureCaption]
  /// under it ("saved so far").
  final String? figure;
  final String? figureLabel;
  final String? figureCaption;

  /// Income green or expense red for a signed figure, or danger.
  final Color? figureColor;

  /// Share of the width the text may use, where the sky holds something on
  /// the right.
  final double room;

  /// Space between the buttons and the title.
  final double gap;

  /// Under the text, full width (Budget's month switcher).
  final Widget? below;

  /// Frosted circle buttons (`CircleIconButton(glass: true)`) on the right.
  final List<Widget> actions;
  final VoidCallback? onBack;

  /// False for a screen that is a tab rather than a pushed page.
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final titleStyle =
        AppTypography.screenTitle.copyWith(color: colors.textPrimary);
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
          SizedBox(height: gap),
          FractionallySizedBox(
            widthFactor: room,
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  // One word shrinks to fit; only several may wrap.
                  child: title.contains(' ')
                      ? Text(title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: titleStyle)
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(title, style: titleStyle)),
                ),
                if (figure case final figure?) ...[
                  const SizedBox(height: 8),
                  if (figureLabel case final label?)
                    Text(label,
                        style: AppTypography.bodyMedium
                            .copyWith(color: figureColor ?? soft)),
                  _figure(figure, colors, soft),
                  if (figureCaption case final caption?)
                    Text(caption,
                        style: AppTypography.bodyMedium.copyWith(color: soft)),
                ] else if (subtitle case final subtitle?) ...[
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: AppTypography.bodyMedium.copyWith(color: soft)),
                ],
              ],
            ),
          ),
          if (below case final below?) ...[const SizedBox(height: 14), below],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  /// One number, never wrapped: it shrinks when it runs out of room.
  Widget _figure(String figure, AppColors colors, Color soft) {
    final digits = figure.indexOf(RegExp(r'\d'));
    final at = digits < 0 ? 0 : digits;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
              text: figure.substring(0, at),
              style: TextStyle(fontSize: 22, color: figureColor ?? soft)),
          TextSpan(text: figure.substring(at)),
        ]),
        maxLines: 1,
        style: AppTypography.moneyStyle(MoneySize.headline)
            .copyWith(fontSize: 42, color: figureColor ?? colors.textPrimary),
      ),
    );
  }
}
