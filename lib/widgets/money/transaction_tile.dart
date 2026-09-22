import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'category_icon.dart';
import 'money_text.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Transaction row: 40px tinted icon, 15/600 title, 12 subtitle with optional
/// #tag chips, 15/700 amount. Selection mode swaps in a checkbox icon and tints
/// the row. Passing [animationDelay] plays a short fade-in (used by the Home
/// preview list only; long lists must not re-animate on every scroll-in). The
/// animation is skipped when the user asked the OS to reduce motion.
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
    this.onTap,
    this.onLongPress,
    this.onTagTap,
    this.animationDelay,
    this.radius = 16,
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
  final Duration? animationDelay;

  /// Corner radius of the row's highlight; 0 when rows sit inside a grouped card.
  final double radius;

  @override
  State<TransactionTile> createState() => _TransactionTileState();
}

class _TransactionTileState extends State<TransactionTile>
    with SingleTickerProviderStateMixin {
  static const _fade = Duration(milliseconds: 220);
  AnimationController? _ctrl;
  Animation<double>? _opacity;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final delay = widget.animationDelay;
    if (_ctrl != null || delay == null || MediaQuery.disableAnimationsOf(context)) return;
    // One controller, delay folded in as an Interval: no timers to leak.
    final total = delay + _fade;
    _ctrl = AnimationController(vsync: this, duration: total)..forward();
    _opacity = CurvedAnimation(
      parent: _ctrl!,
      curve: Interval(delay.inMilliseconds / total.inMilliseconds, 1, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final row = Semantics(
          container: true,
          button: widget.onTap != null,
          selected: widget.selected,
          label: '${widget.title}, ${widget.subtitle}, ${MoneyText.spoken(widget.type, widget.amount, widget.currencySymbol)}',
          excludeSemantics: true,
          child: InkWell(
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            borderRadius: BorderRadius.circular(widget.radius),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
              decoration: BoxDecoration(
                color: widget.selected
                    ? colors.primaryContainer
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(widget.radius),
              ),
              child: Row(
                children: [
                  if (widget.selectionMode) ...[
                    Icon(
                      widget.selected
                          ? Symbols.check_box_rounded
                          : Symbols.check_box_outline_blank_rounded,
                      size: 22,
                      color: widget.selected
                          ? colors.primary
                          : colors.textDisabled,
                    ),
                    const SizedBox(width: 12),
                  ],
                  CategoryIcon(icon: widget.icon, color: widget.iconColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelLarge
                              .copyWith(color: colors.textPrimary),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                widget.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySmall
                                    .copyWith(color: colors.textSecondary),
                              ),
                            ),
                            for (final t in widget.tags.take(2))
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => widget.onTagTap?.call(t),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: colors.primaryContainer,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '#$t',
                                      style: AppTypography.labelSmall.copyWith(
                                        letterSpacing: 0,
                                        color: colors.primary,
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
                  MoneyText(
                    amount: widget.amount,
                    type: widget.type,
                    size: MoneySize.body,
                    currencySymbol: widget.currencySymbol,
                  ),
                ],
              ),
            ),
          ),
        );
    return _opacity == null ? row : FadeTransition(opacity: _opacity!, child: row);
  }
}
