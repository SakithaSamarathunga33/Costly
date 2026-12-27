import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/money_input.dart';
import '../../utils/split.dart';
import '../inputs/app_text_field.dart';
import '../inputs/category_selector.dart';

/// Rows of category + amount that divide one bill, with a live
/// "left to assign" line. Starts with two rows on the first two categories.
class SplitEditor extends StatefulWidget {
  const SplitEditor({
    super.key,
    required this.total,
    required this.options,
    required this.currencySymbol,
    required this.onChanged,
    this.initialParts = const [],
  });

  /// Parts typed before (the form keeps them while the user steps back to
  /// the amount), so returning here does not start over.
  final List<SplitPart> initialParts;

  final double total;
  final List<CategoryOption> options;
  final String currencySymbol;
  final ValueChanged<List<SplitPart>> onChanged;

  @override
  State<SplitEditor> createState() => _SplitEditorState();
}

class _Row {
  _Row(this.category, [double amount = 0])
      : amount = moneyController(amount <= 0 ? '' : _text(amount));
  String category;
  final TextEditingController amount;

  static String _text(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}

class _SplitEditorState extends State<SplitEditor> {
  late final List<_Row> _rows = widget.initialParts.length >= 2
      ? [for (final p in widget.initialParts) _Row(p.category, p.amount)]
      : [
          for (var i = 0; i < 2; i++)
            _Row(widget.options.isEmpty
                ? ''
                : widget.options[i < widget.options.length ? i : 0].name),
        ];

  /// Whole cents, so the saved parts always add up the way they read.
  List<SplitPart> get _parts => [
        for (final r in _rows)
          SplitPart(
              r.category, toCents(double.tryParse(r.amount.text.trim()) ?? 0)),
      ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onChanged(_parts);
    });
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.amount.dispose();
    }
    super.dispose();
  }

  void _changed() {
    setState(() {});
    widget.onChanged(_parts);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final remaining = splitRemaining(widget.total, _parts.map((p) => p.amount));
    final money = NumberFormat('#,##0.##');
    final status = remaining == 0
        ? 'Adds up'
        : remaining > 0
            ? '${widget.currencySymbol} ${money.format(remaining)} left to assign'
            : '${widget.currencySymbol} ${money.format(-remaining)} over the total';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _rows.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    // Same surface and radius as the app's popup menus.
                    dropdownColor: context.colors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    value:
                        widget.options.any((o) => o.name == _rows[i].category)
                            ? _rows[i].category
                            : null,
                    hint: const Text('Category'),
                    items: [
                      for (final o in widget.options)
                        DropdownMenuItem(value: o.name, child: Text(o.name)),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      _rows[i].category = v;
                      _changed();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 120,
                  child: AppTextField(
                    key: ValueKey('split-amount-$i'),
                    label: 'Amount',
                    controller: _rows[i].amount,
                    hint: '0',
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => _changed(),
                  ),
                ),
                if (_rows.length > 2)
                  IconButton(
                    tooltip: 'Remove part',
                    icon: Icon(Symbols.close_rounded,
                        size: 18, color: colors.textSecondary),
                    onPressed: () {
                      _rows.removeAt(i).amount.dispose();
                      _changed();
                    },
                  ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: Text(status,
                  style: AppTypography.bodyMedium.copyWith(
                      color: remaining == 0
                          ? colors.lavender
                          : colors.textSecondary)),
            ),
            TextButton.icon(
              onPressed: () {
                _rows.add(_Row(
                    widget.options.isEmpty ? '' : widget.options.first.name));
                _changed();
              },
              icon: const Icon(Symbols.add_rounded, size: 18),
              label: const Text('Add part'),
            ),
          ],
        ),
      ],
    );
  }
}
