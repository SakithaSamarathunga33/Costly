import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../utils/countries.dart';
import 'search_field.dart';

/// The searchable country list, for setup and Profile. [suggested] (the
/// phone's own region) comes first while nothing is typed. Lazy, in a box of
/// [height]: there are about 240.
class CountryList extends StatefulWidget {
  const CountryList({
    super.key,
    required this.selected,
    required this.onPick,
    required this.height,
    this.suggested,
  });

  final String? selected;
  final String? suggested;
  final ValueChanged<String> onPick;
  final double height;

  @override
  State<CountryList> createState() => _CountryListState();
}

class _CountryListState extends State<CountryList> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final found = searchCountries(_query);
    final first = _query.trim().isEmpty ? widget.suggested : null;
    final codes = [
      if (first != null) first,
      ...found.where((c) => c != first),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchField(
          controller: _search,
          hint: 'Search country',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: widget.height,
          child: codes.isEmpty
              ? Center(
                  child: Text('No country matches "${_query.trim()}"',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodyMedium
                          .copyWith(color: colors.textSecondary)),
                )
              : ListView.separated(
                  primary: false,
                  padding: EdgeInsets.zero,
                  itemCount: codes.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, thickness: 1, color: colors.border),
                  itemBuilder: (_, i) => _row(colors, codes[i]),
                ),
        ),
      ],
    );
  }

  Widget _row(AppColors colors, String code) {
    final selected = code == widget.selected;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: () => widget.onPick(code),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Text(countryFlag(code),
                    style: const TextStyle(fontSize: 22)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(kCountries[code]!,
                    style: AppTypography.labelLarge.copyWith(
                        fontWeight: selected ? FontWeight.w600 : null,
                        color: colors.textPrimary)),
              ),
              if (selected)
                Icon(Symbols.check_rounded, size: 21, color: colors.lavender),
            ],
          ),
        ),
      ),
    );
  }
}
