import 'package:flutter/material.dart';
import '../app_animations.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/shops.dart';
import 'category_icon.dart';
import 'shop_logo.dart';
import 'money_text.dart';

/// Transaction row: 44px tinted squircle, 15/600 title with an optional repeat
/// glyph, "category · time" subtitle and the amount in Geist on the right.
///
/// Expense amounts use the foreground colour and a "−"; income is green with a
/// "+", so the two never rely on colour alone. Rows are separated by a hairline
/// rather than sitting in individual cards.
class TransactionTile extends StatefulWidget {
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
    this.recurring = false,
    this.split = false,
    this.hasReceipt = false,
    this.showDivider = true,
    this.onTap,
    this.onLongPress,
    this.onTagTap,
    this.onDelete,
    this.onSelect,
    this.animationDelay,
    this.radius = AppRadius.sm,
    this.card = false,
  });

  /// Activity's look: each row its own bordered card with a trailing chevron,
  /// instead of hairline-separated rows.
  final bool card;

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

  /// Draws the repeat glyph next to the title.
  final bool recurring;

  /// One part of a split bill: a small "Split" chip after the title.
  final bool split;

  /// A receipt photo is attached: a small receipt glyph after the title.
  final bool hasReceipt;

  /// Hairline under the row. Off for the last row of a group.
  final bool showDivider;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<String>? onTagTap;

  /// Delete / Select as screen-reader actions. Swipe and long press are the
  /// visual gestures for these and cannot be discovered without sight.
  final VoidCallback? onDelete;
  final VoidCallback? onSelect;

  /// Plays a short fade + 20px slide in. Home preview list only — long lists
  /// must not re-animate on every scroll-in.
  final Duration? animationDelay;

  /// Corner radius of the row's pressed/selected highlight.
  final double radius;

  @override
  State<TransactionTile> createState() => _TransactionTileState();
}

class _TransactionTileState extends State<TransactionTile>
    with SingleTickerProviderStateMixin {
  static const _enter = Duration(milliseconds: 280);
  AnimationController? _ctrl;
  bool? _still; // see StaggeredColumn
  Animation<double>? _opacity;
  Animation<Offset>? _offset;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final delay = widget.animationDelay;
    if (_ctrl != null || delay == null || (_still ??= noMotion(context))) {
      return;
    }
    // One controller, delay folded in as an Interval: no timers to leak.
    final total = delay + _enter;
    _ctrl = AnimationController(vsync: this, duration: total)..forward();
    final curve = CurvedAnimation(
      parent: _ctrl!,
      curve: Interval(delay.inMilliseconds / total.inMilliseconds, 1,
          curve: AppMotion.entrance),
    );
    _opacity = curve;
    // x 20 -> 0, expressed as a fraction of the row width at build time.
    _offset = Tween<Offset>(begin: const Offset(0.06, 0), end: Offset.zero)
        .animate(curve);
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Only spending shows a shop: "Daraz refund" is income, not a purchase.
    final shop =
        widget.type == MoneyType.expense ? shopForTitle(widget.title) : null;
    final shownTags = widget.tags.take(2).toList();
    final colors = context.colors;
    // While selecting, a tap anywhere on the row toggles it.
    final onTagTap = widget.selectionMode ? null : widget.onTagTap;
    // Soft red with "−" for expenses, green with "+" for income; transfers
    // move money between wallets, so they stay neutral.
    final amountColor = switch (widget.type) {
      MoneyType.income => colors.income,
      MoneyType.expense => colors.expense,
      _ => colors.textPrimary,
    };

    final row = Semantics(
      container: true,
      button: widget.onTap != null,
      selected: widget.selected,
      label: '${widget.title}, ${widget.subtitle}, '
          '${MoneyText.spoken(widget.type, widget.amount, widget.currencySymbol)}'
          '${widget.recurring ? ', recurring' : ''}'
          '${widget.split ? ', split' : ''}'
          '${widget.hasReceipt ? ', has receipt' : ''}'
          '${shownTags.isEmpty ? '' : ', tags ${shownTags.map((t) => '#$t').join(' ')}'}',
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      customSemanticsActions: {
        if (widget.onSelect != null && !widget.selectionMode)
          const CustomSemanticsAction(label: 'Select'): widget.onSelect!,
        if (widget.onDelete != null && !widget.selectionMode)
          const CustomSemanticsAction(label: 'Delete'): widget.onDelete!,
        // The chips are visual only (the row hides its children from
        // assistive tech), so each tag gets an action instead.
        if (onTagTap != null)
          for (final t in shownTags)
            CustomSemanticsAction(label: 'Filter by #$t'): () => onTagTap(t),
      },
      excludeSemantics: true,
      child: InkWell(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        borderRadius: BorderRadius.circular(widget.radius),
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fast),
          padding: widget.card
              ? const EdgeInsets.fromLTRB(12, 12, 8, 12)
              : const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          decoration: widget.card
              ? BoxDecoration(
                  color: widget.selected
                      ? Color.alphaBlend(colors.primary.withValues(alpha: 0.18),
                          colors.surface)
                      : colors.surface,
                  borderRadius: BorderRadius.circular(widget.radius),
                  border: Border.all(
                      color: widget.selected
                          ? colors.primary.withValues(alpha: 0.5)
                          : colors.border),
                  boxShadow: AppShadows.card(colors),
                )
              : BoxDecoration(
                  color: widget.selected
                      ? colors.primary.withValues(alpha: 0.18)
                      : Colors.transparent,
                  // Rounded only for the selected tint: on the divider a
                  // radius curls the line's ends up into a box outline.
                  borderRadius: widget.selected
                      ? BorderRadius.circular(widget.radius)
                      : null,
                  border: widget.showDivider && !widget.selected
                      ? Border(
                          bottom: BorderSide(
                              color: colors.border.withValues(alpha: 0.7)))
                      : null,
                ),
          child: LayoutBuilder(
              builder: (context, box) => Row(
                    children: [
                      // The check sits on the icon, not in a column of its
                      // own: a narrower row would wrap its tags and grow.
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // An expense titled after a shop shows the shop.
                          if (shop != null)
                            ShopLogo(shop: shop)
                          else
                            CategoryIcon(
                                icon: widget.icon, color: widget.iconColor),
                          if (widget.selectionMode)
                            Positioned(
                              right: -6,
                              bottom: -6,
                              child: _SelectMark(selected: widget.selected),
                            ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              runSpacing: 3,
                              children: [
                                Text(
                                  widget.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelLarge
                                      .copyWith(color: colors.textPrimary),
                                ),
                                if (widget.recurring) ...[
                                  const SizedBox(width: 6),
                                  Icon(Symbols.repeat_rounded,
                                      size: 13, color: colors.textSecondary),
                                ],
                                if (widget.hasReceipt) ...[
                                  const SizedBox(width: 6),
                                  Icon(Symbols.receipt_long_rounded,
                                      size: 14, color: colors.textSecondary),
                                ],
                                if (widget.split) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: colors.surfaceVariant,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text('Split',
                                        style: AppTypography.labelSmall
                                            .copyWith(color: colors.lavender)),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              runSpacing: 4,
                              children: [
                                Text(
                                  widget.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySmall
                                      .copyWith(color: colors.textSecondary),
                                ),
                                for (final t in shownTags)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: onTagTap == null
                                          ? null
                                          : () => onTagTap(t),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: colors.primary
                                              .withValues(alpha: 0.22),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '#$t',
                                          style:
                                              AppTypography.bodySmall.copyWith(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: colors.lavender,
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
                      const SizedBox(width: 10),
                      // Large text or a huge amount shrinks the figure instead of
                      // squeezing the title column to nothing.
                      ConstrainedBox(
                        constraints:
                            BoxConstraints(maxWidth: box.maxWidth * 0.42),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: MoneyText(
                            amount: widget.amount,
                            type: widget.type,
                            size: MoneySize.body,
                            currencySymbol: widget.currencySymbol,
                            colorOverride: amountColor,
                          ),
                        ),
                      ),
                      if (widget.card && !widget.selectionMode) ...[
                        const SizedBox(width: 6),
                        Icon(Symbols.chevron_right_rounded,
                            size: 20, color: colors.textSecondary),
                      ],
                    ],
                  )),
        ),
      ),
    );

    if (_opacity == null) return row;
    return FadeTransition(
      opacity: _opacity!,
      child: SlideTransition(position: _offset!, child: row),
    );
  }
}

/// The round check on a row's icon while selecting, ringed in the page colour
/// so it reads on any logo.
class _SelectMark extends StatelessWidget {
  const _SelectMark({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DecoratedBox(
      decoration:
          BoxDecoration(shape: BoxShape.circle, color: colors.background),
      child: Icon(
        selected
            ? Symbols.check_circle_rounded
            : Symbols.radio_button_unchecked_rounded,
        fill: selected ? 1 : 0,
        size: 24,
        color: selected ? colors.lavender : colors.unselectedGlyph,
      ),
    );
  }
}
