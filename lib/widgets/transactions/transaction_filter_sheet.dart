import '../feedback/tappable.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/transaction_filters.dart';
import '../layout/section_header.dart';
import '../feedback/app_button.dart';
import '../inputs/filter_chip_row.dart';
import '../inputs/segmented_toggle.dart';
import '../inputs/wallet_picker.dart';
import '../layout/app_bottom_sheet.dart';
import '../money/money_text.dart';

/// Everything the transactions list filters by, in one value so the screen can
/// swap the whole set atomically when the sheet returns.
class TransactionFilters {
  const TransactionFilters({
    this.typeIndex = 0,
    this.categories = const {},
    this.range,
    this.minAmount = 0,
    this.maxAmount,
    this.walletIds = const {},
  });

  /// 0 = all, 1 = income, 2 = expenses, 3 = transfers.
  final int typeIndex;
  final Set<String> categories;

  /// Wallet ids to keep; empty means every wallet.
  final Set<String> walletIds;

  /// Null means the month on screen; every month is [kAllTime].
  final DateTimeRange? range;
  final double minAmount;

  /// Null means "no ceiling" — the amount filter is off.
  final double? maxAmount;

  bool get isActive =>
      typeIndex != 0 ||
      categories.isNotEmpty ||
      range != null ||
      maxAmount != null ||
      walletIds.isNotEmpty;

  int get activeCount =>
      (typeIndex != 0 ? 1 : 0) +
      categories.length +
      (range != null ? 1 : 0) +
      (maxAmount != null ? 1 : 0) +
      walletIds.length;

  TransactionFilters copyWith({
    int? typeIndex,
    Set<String>? categories,
    DateTimeRange? range,
    bool clearRange = false,
    double? minAmount,
    double? maxAmount,
    bool clearAmount = false,
    Set<String>? walletIds,
  }) =>
      TransactionFilters(
        typeIndex: typeIndex ?? this.typeIndex,
        categories: categories ?? this.categories,
        range: clearRange ? null : (range ?? this.range),
        minAmount: clearAmount ? 0 : (minAmount ?? this.minAmount),
        maxAmount: clearAmount ? null : (maxAmount ?? this.maxAmount),
        walletIds: walletIds ?? this.walletIds,
      );
}

/// Filter sheet from the design: type, categories, a date-range preset row and
/// an amount range, scrolling over a pinned Reset / Apply. Returns null when
/// dismissed.
Future<TransactionFilters?> showTransactionFilterSheet(
  BuildContext context, {
  required TransactionFilters initial,
  required List<String> categories,
  required double amountCeiling,
  required String currencySymbol,
  required DateTime month,
  List<WalletOption> wallets = const [],
}) async {
  final draft = ValueNotifier<TransactionFilters>(initial);
  final result = await showAppBottomSheet<TransactionFilters>(
    context,
    child: ValueListenableBuilder<TransactionFilters>(
      valueListenable: draft,
      builder: (_, __, ___) => _FilterSheetBody(
        draft: draft,
        categories: categories,
        amountCeiling: amountCeiling,
        currencySymbol: currencySymbol,
        month: month,
        wallets: wallets,
      ),
    ),
    action: Builder(
      builder: (ctx) {
        final reset = AppButton(
          label: 'Reset',
          variant: AppButtonVariant.outline,
          onPressed: () => draft.value = const TransactionFilters(),
        );
        final apply = AppButton(
          label: 'Apply filters',
          onPressed: () => Navigator.of(ctx).pop(draft.value),
        );
        // Side by side, large text would cut the labels.
        if (MediaQuery.textScalerOf(ctx).scale(1) > 1.3) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [reset, const SizedBox(height: 10), apply],
          );
        }
        return Row(
          children: [
            Expanded(child: reset),
            const SizedBox(width: 10),
            Expanded(flex: 2, child: apply),
          ],
        );
      },
    ),
  );
  draft.dispose();
  return result;
}

class _FilterSheetBody extends StatefulWidget {
  const _FilterSheetBody({
    required this.draft,
    required this.categories,
    required this.amountCeiling,
    required this.currencySymbol,
    required this.month,
    this.wallets = const [],
  });

  /// The choices so far, shared with the pinned Reset / Apply.
  final ValueNotifier<TransactionFilters> draft;
  final List<String> categories;
  final double amountCeiling;
  final String currencySymbol;

  /// The month on screen, which applies while no range is chosen.
  final DateTime month;

  /// The WALLET chip row appears only with more than one.
  final List<WalletOption> wallets;

  @override
  State<_FilterSheetBody> createState() => _FilterSheetBodyState();
}

class _FilterSheetBodyState extends State<_FilterSheetBody> {
  TransactionFilters get _f => widget.draft.value;
  set _f(TransactionFilters f) => widget.draft.value = f;

  late final double _ceiling = _roundUp(widget.amountCeiling);
  late final List<double> _steps = amountSteps(_ceiling);
  bool _showAllCategories = false;

  /// Slider ceilings land on a readable step (5k, 10k, 50k …).
  static double _roundUp(double v) {
    if (v <= 0) return 1000;
    final step = v <= 10000
        ? 1000.0
        : v <= 100000
            ? 5000.0
            : 50000.0;
    return (v / step).ceil() * step;
  }

  Future<void> _pickCustomRange() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final range = _f.range;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: today,
      // "This month" ends after today, which the picker refuses.
      initialDateRange: range == null || range == kAllTime
          ? null
          : DateTimeRange(
              start: range.start,
              end: range.end.isAfter(today) ? today : range.end),
    );
    if (picked != null && mounted) {
      setState(() => _f = _f.copyWith(range: picked));
    }
  }

  void _preset(DateTimeRange? range) {
    HapticFeedback.selectionClick();
    setState(() => _f = range == null
        ? _f.copyWith(clearRange: true)
        : _f.copyWith(range: range));
  }

  bool _isPreset(DateTimeRange? candidate) {
    final r = _f.range;
    if (r == null || candidate == null) return r == candidate;
    return DateUtils.isSameDay(r.start, candidate.start) &&
        DateUtils.isSameDay(r.end, candidate.end);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    final thisWeek = DateTimeRange(
        start: today.subtract(Duration(days: today.weekday - 1)), end: today);
    // The month on screen needs no range, so its chip carries null.
    final lastMonth = DateTime(now.year, now.month - 1);
    final onThis = DateUtils.isSameMonth(widget.month, now);
    final onLast = DateUtils.isSameMonth(widget.month, lastMonth);
    final presets = <(String, DateTimeRange?)>[
      if (!onThis && !onLast) (periodLabel(monthRange(widget.month)), null),
      ('This week', thisWeek),
      ('This month', onThis ? null : monthRange(now)),
      ('Last month', onLast ? null : monthRange(lastMonth)),
      ('All time', kAllTime),
    ];

    final visibleCategories = _showAllCategories
        ? widget.categories
        : widget.categories.take(7).toList();
    final hidden = widget.categories.length - visibleCategories.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: Text('Filters',
                  style: AppTypography.titleLarge
                      .copyWith(color: colors.textPrimary)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colors.surfaceVariant,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              // Reset keeps the sheet open, so the new count is spoken.
              child: Semantics(
                liveRegion: true,
                child: Text(
                  '${_f.activeCount} active',
                  style: AppTypography.bodySmall
                      .copyWith(fontSize: 12, color: colors.textSecondary),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        _label('Type'),
        SegmentedToggle<int>(
          height: 46,
          options: const [
            SegmentOption(0, 'All'),
            SegmentOption(1, 'Income'),
            SegmentOption(2, 'Expense'),
            SegmentOption(3, 'Transfer'),
          ],
          value: _f.typeIndex,
          onChanged: (i) => setState(() => _f = _f.copyWith(typeIndex: i)),
        ),
        if (widget.categories.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          _label('Category'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in visibleCategories)
                AppFilterChip(
                  label: c,
                  selected: _f.categories.contains(c),
                  onTap: () {
                    final next = Set<String>.from(_f.categories);
                    next.contains(c) ? next.remove(c) : next.add(c);
                    setState(() => _f = _f.copyWith(categories: next));
                  },
                ),
              if (hidden > 0)
                Tappable(
                  minSize: 44,
                  radius: AppRadius.sm,
                  onTap: () => setState(() => _showAllCategories = true),
                  child: SizedBox(
                    height: 44,
                    child: Center(
                      widthFactor: 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Text('+$hidden more',
                            style: AppTypography.labelMedium
                                .copyWith(color: colors.lavender)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (widget.wallets.length > 1) ...[
          const SizedBox(height: AppSpacing.xl),
          _label('Wallet'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final w in widget.wallets)
                AppFilterChip(
                  label: w.name,
                  selected: _f.walletIds.contains(w.id),
                  onTap: () {
                    final next = Set<String>.from(_f.walletIds);
                    next.contains(w.id) ? next.remove(w.id) : next.add(w.id);
                    setState(() => _f = _f.copyWith(walletIds: next));
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        _label('Date range'),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (label, range) in presets)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: AppFilterChip(
                    label: label,
                    showCheck: false,
                    selected: _isPreset(range),
                    onTap: () => _preset(range),
                  ),
                ),
              AppFilterChip(
                label: 'Custom',
                showCheck: false,
                selected: !presets.any((p) => _isPreset(p.$2)),
                onTap: _pickCustomRange,
              ),
            ],
          ),
        ),
        if (_f.range case final range? when range != kAllTime) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Symbols.calendar_today_rounded,
                  size: 15, color: colors.textSecondary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  periodLabel(range),
                  style: AppTypography.bodySmall
                      .copyWith(color: colors.textSecondary),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            _label('Amount', padded: false),
            Text(
              '${AppMoneyFormat.currency(widget.currencySymbol, _f.minAmount, decimalDigits: 0)}'
              ' – '
              '${AppMoneyFormat.currency(widget.currencySymbol, _f.maxAmount ?? _ceiling, decimalDigits: 0)}',
              style: AppTypography.moneyStyle(MoneySize.body)
                  .copyWith(fontSize: 14, color: colors.textPrimary),
            ),
          ],
        ),
        const SizedBox(height: 6),
        RangeSlider(
          values: RangeValues(
            nearestStep(_steps, _f.minAmount).toDouble(),
            nearestStep(_steps, _f.maxAmount ?? _ceiling).toDouble(),
          ),
          min: 0,
          // Positions are steps, not money, so small amounts get more room.
          max: _steps.length - 1,
          divisions: _steps.length - 1,
          semanticFormatterCallback: (v) => AppMoneyFormat.currency(
              widget.currencySymbol, _steps[v.round()],
              decimalDigits: 0),
          activeColor: colors.primary,
          inactiveColor: colors.surfaceVariant,
          onChanged: (v) {
            HapticFeedback.selectionClick();
            final min = _steps[v.start.round()];
            final max = _steps[v.end.round()];
            setState(() => _f = _f.copyWith(
                  minAmount: min,
                  maxAmount: max,
                  clearAmount: min <= 0 && max >= _ceiling,
                ));
          },
        ),
      ],
    );
  }

  Widget _label(String text, {bool padded = true}) => Padding(
        padding: EdgeInsets.only(bottom: padded ? 10 : 0),
        child: OverlineText(
          text,
          style: AppTypography.labelSmall.copyWith(
              letterSpacing: 1.2, color: context.colors.textSecondary),
        ),
      );
}
