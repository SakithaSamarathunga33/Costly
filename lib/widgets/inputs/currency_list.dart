import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart';
import 'search_field.dart';

/// The searchable currency list shown inside a bottom sheet.
class CurrencyList extends StatefulWidget {
  const CurrencyList({
    super.key,
    required this.selected,
    required this.onPick,
  });

  final String selected;
  final ValueChanged<String> onPick;

  @override
  State<CurrencyList> createState() => _CurrencyListState();
}

class _CurrencyListState extends State<CurrencyList> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final q = _query.toLowerCase();
    final items = kCurrencyOptions
        .where((c) =>
            q.isEmpty ||
            (c['name'] ?? '').toLowerCase().contains(q) ||
            (c['code'] ?? '').toLowerCase().contains(q))
        .toList();
    return Column(
      children: [
        SearchField(
          controller: _searchCtrl,
          hint: 'Search currency',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 8),
        for (final c in items)
          Semantics(
              button: true,
              selected: c['code'] == widget.selected,
              child: InkWell(
                onTap: () => widget.onPick(c['code'] ?? 'USD'),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: colors.border))),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: colors.surfaceVariant,
                            borderRadius: BorderRadius.circular(12)),
                        child: Text(c['symbol'] ?? '\$',
                            style: AppTypography.labelMedium.copyWith(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c['name'] ?? '',
                                style: AppTypography.labelMedium.copyWith(
                                    fontSize: 14, color: colors.textPrimary)),
                            Text(c['code'] ?? '',
                                style: AppTypography.bodySmall.copyWith(
                                    fontSize: 12, color: colors.textSecondary)),
                          ],
                        ),
                      ),
                      if (c['code'] == widget.selected)
                        Icon(Symbols.check_rounded,
                            size: 21, color: colors.lavender),
                    ],
                  ),
                ),
              )),
      ],
    );
  }
}
