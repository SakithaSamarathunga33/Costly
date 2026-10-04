import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';

/// Day header: uppercase label on the left, the day's signed net on the right.
/// Used both inline and as the pinned header of a day group.
class DateGroupHeader extends StatelessWidget {
  const DateGroupHeader({
    super.key,
    required this.date,
    required this.net,
    this.currencySymbol = '\$',
    this.useRelativeLabels = true,
    this.opaque = false,
  });

  final DateTime date;
  final double net;
  final String currencySymbol;
  final bool useRelativeLabels;

  /// Fills the background so pinned headers do not show rows through them.
  final bool opaque;

  String get label {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (useRelativeLabels && day == today) return 'Today';
    if (useRelativeLabels && day == today.subtract(const Duration(days: 1))) {
      return 'Yesterday';
    }
    return DateFormat('d MMMM').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final sign = net > 0 ? '+ ' : (net < 0 ? '− ' : '');
    return Container(
      color: opaque ? colors.background : null,
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Sentence case in the data and for screen readers; the small-caps
          // look is display only.
          Semantics(
            header: true,
            label: label,
            excludeSemantics: true,
            child: Text(
              label.toUpperCase(),
              style: AppTypography.labelSmall
                  .copyWith(letterSpacing: 1.2, color: colors.textSecondary),
            ),
          ),
          Text(
            '$sign${AppMoneyFormat.currency(currencySymbol, net.abs(), decimalDigits: 0)}',
            // Green only for a net inflow, which also carries its "+".
            style: AppTypography.moneyStyle(MoneySize.body).copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: net > 0 ? colors.income : colors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Pins [DateGroupHeader] to the top of its group while the group scrolls.
class StickyDateHeader extends SliverPersistentHeaderDelegate {
  StickyDateHeader({
    required this.date,
    required this.net,
    required this.currencySymbol,
    required this.useRelativeLabels,
  });

  final DateTime date;
  final double net;
  final String currencySymbol;
  final bool useRelativeLabels;

  static const double _height = 38;

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
          BuildContext context, double shrinkOffset, bool overlapsContent) =>
      // The child has to fill the extent exactly: a pinned header whose child
      // is shorter than maxExtent trips the sliver geometry assert.
      SizedBox(
        height: _height,
        child: DateGroupHeader(
          date: date,
          net: net,
          currencySymbol: currencySymbol,
          useRelativeLabels: useRelativeLabels,
          opaque: true,
        ),
      );

  @override
  bool shouldRebuild(covariant StickyDateHeader old) =>
      old.date != date ||
      old.net != net ||
      old.currencySymbol != currencySymbol ||
      old.useRelativeLabels != useRelativeLabels;
}
