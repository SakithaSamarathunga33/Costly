import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';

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
      child: SizedBox(
        height: 48,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              color: active ? colors.primaryContainer : colors.surface,
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(color: active ? colors.primary : colors.border),
            ),
            child: Text(
              text,
              style: AppTypography.labelMedium.copyWith(color: active ? colors.primary : colors.textSecondary),
            ),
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
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: () => _pick(context),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            decoration: BoxDecoration(
              color: colors.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today_outlined, color: colors.textSecondary, size: 20),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    DateFormat('MMM d, yyyy').format(value),
                    style: AppTypography.bodyLarge.copyWith(color: colors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ),
        Row(
          children: [
            if (_inRange(yesterday)) _chip(context, 'Yesterday', yesterday),
            if (_inRange(yesterday) && _inRange(now)) const SizedBox(width: AppSpacing.sm),
            if (_inRange(now)) _chip(context, 'Today', now),
          ],
        ),
      ],
    );
  }
}
