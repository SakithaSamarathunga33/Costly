import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Design date row: bordered calendar field (flex) + "Today" / "Yest." quick pills.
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
    return !day.isBefore(DateUtils.dateOnly(firstDate)) && !day.isAfter(DateUtils.dateOnly(lastDate));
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

  Widget _chip(BuildContext context, String text, DateTime day) {
    final colors = context.colors;
    final active = DateUtils.isSameDay(value, day);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(day),
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? colors.primaryContainer : colors.surfaceVariant,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          text,
          style: AppTypography.labelMedium.copyWith(
            fontSize: 12,
            fontWeight: active ? FontWeight.w700 : FontWeight.w600,
            color: active ? colors.primary : colors.textSecondary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
        const SizedBox(height: 7),
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _pick(context),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: colors.borderStrong),
                  ),
                  child: Row(
                    children: [
                      Icon(Symbols.calendar_today_rounded, color: colors.textSecondary, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          DateFormat('d MMM yyyy').format(value),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodyLarge.copyWith(fontSize: 14, color: colors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_inRange(now)) ...[const SizedBox(width: 6), _chip(context, 'Today', now)],
            if (_inRange(yesterday)) ...[const SizedBox(width: 6), _chip(context, 'Yest.', yesterday)],
          ],
        ),
      ],
    );
  }
}
