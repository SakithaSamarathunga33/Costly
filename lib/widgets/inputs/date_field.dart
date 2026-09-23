import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

/// Detail pill that opens the platform date picker, plus Today / Yesterday
/// shortcuts. Same 40px r12 pill the add sheet uses for its other details.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.label = 'Date',
  });

  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final String label;

  bool _inRange(DateTime d) {
    final day = DateUtils.dateOnly(d);
    return !day.isBefore(DateUtils.dateOnly(firstDate)) &&
        !day.isAfter(DateUtils.dateOnly(lastDate));
  }

  Future<void> _pick(BuildContext context) async {
    final initial = value.isAfter(lastDate)
        ? lastDate
        : (value.isBefore(firstDate) ? firstDate : value);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final isToday = DateUtils.isSameDay(value, now);
    final isYesterday = DateUtils.isSameDay(value, yesterday);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style:
                AppTypography.labelSmall.copyWith(color: colors.textSecondary)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: DetailPill(
                icon: Symbols.calendar_today_rounded,
                label: isToday
                    ? 'Today'
                    : isYesterday
                        ? 'Yesterday'
                        : DateFormat('d MMM yyyy').format(value),
                active: true,
                onTap: () => _pick(context),
              ),
            ),
            if (_inRange(now) && !isToday) ...[
              const SizedBox(width: 8),
              DetailPill(
                label: 'Today',
                onTap: () => onChanged(now),
              ),
            ],
            if (_inRange(yesterday) && !isYesterday) ...[
              const SizedBox(width: 8),
              DetailPill(
                label: 'Yest.',
                onTap: () => onChanged(yesterday),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// 40px r12 pill on the secondary surface — the add sheet's detail row, the
/// filter chips and the quick date shortcuts all use it.
class DetailPill extends StatelessWidget {
  const DetailPill({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.active = false,
    this.selected = false,
    this.trailing,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  /// Filled state — the value is set (vs. a placeholder such as "Add a note").
  final bool active;

  /// Brand-tinted state used by multi-select filter chips.
  final bool selected;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fast),
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected
                ? colors.primary.withValues(alpha: 0.26)
                : colors.surfaceVariant,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: selected
                ? Border.all(color: colors.primary.withValues(alpha: 0.7))
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon,
                    size: 16,
                    color: selected ? colors.lavender : colors.textSecondary),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelMedium.copyWith(
                    fontWeight:
                        active || selected ? FontWeight.w600 : FontWeight.w400,
                    color: active || selected
                        ? colors.textPrimary
                        : colors.textSecondary,
                  ),
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 6), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}
