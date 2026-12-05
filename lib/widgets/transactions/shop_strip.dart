import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/shops.dart';
import '../feedback/tappable.dart';
import '../inputs/search_field.dart';
import '../layout/app_bottom_sheet.dart';
import '../money/shop_logo.dart';

/// Shops the add sheet offers without opening the full list.
const List<String> _kQuickKeys = [
  'keells', 'cargills', 'pickme', 'uber_eats', 'dialog', 'netflix', //
  'daraz', 'kfc',
];

List<Shop> get kQuickShops => [for (final k in _kQuickKeys) shopByKey(k)!];

/// The add sheet's Shops row: round brand tiles in a sideways row, then More
/// (the full grouped, searchable list). A tap picks a shop; tapping the
/// picked one clears it. A shop picked from More leads the row.
class ShopStrip extends StatelessWidget {
  const ShopStrip(
      {super.key, required this.selected, required this.onSelected});

  final Shop? selected;
  final ValueChanged<Shop?> onSelected;

  void _tap(Shop shop) => onSelected(shop.key == selected?.key ? null : shop);

  @override
  Widget build(BuildContext context) {
    final shops = [
      if (selected case final s? when !_kQuickKeys.contains(s.key)) s,
      ...kQuickShops,
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final s in shops)
            _ShopTile(
              shop: s,
              selected: s.key == selected?.key,
              onTap: () => _tap(s),
            ),
          _MoreTile(onTap: () async {
            final picked = await showAllShopsSheet(context);
            if (picked != null) onSelected(picked);
          }),
        ],
      ),
    );
  }
}

const double _kTileWidth = 68;

class _ShopTile extends StatelessWidget {
  const _ShopTile(
      {required this.shop, required this.selected, required this.onTap});

  final Shop shop;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      width: _kTileWidth,
      child: Tappable(
        label: '${shop.name}, shop',
        selected: selected,
        radius: AppRadius.md,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: AppMotion.of(context, AppMotion.fast),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                      width: 2,
                      color: selected ? colors.lavender : Colors.transparent),
                ),
                child: ShopLogo(shop: shop, size: 46),
              ),
              const SizedBox(height: 4),
              // Two lines, so "Uber" and "Uber Eats" stay apart at 2x text.
              Text(
                shop.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.labelMedium.copyWith(
                    fontSize: 12,
                    color: selected ? colors.lavender : colors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      width: _kTileWidth,
      child: Tappable(
        label: 'All shops',
        radius: AppRadius.md,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: colors.surfaceVariant,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.border),
                ),
                child: Icon(Symbols.grid_view_rounded,
                    size: 22, color: colors.lavender),
              ),
              const SizedBox(height: 4),
              Text('More',
                  maxLines: 1,
                  style: AppTypography.labelMedium
                      .copyWith(fontSize: 12, color: colors.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Every shop, grouped (`ShopGroup` order) and searchable by name; pops with
/// the shop tapped.
Future<Shop?> showAllShopsSheet(BuildContext context) =>
    showAppBottomSheet<Shop>(
      context,
      title: 'All shops',
      child: const _AllShops(),
    );

class _AllShops extends StatefulWidget {
  const _AllShops();

  @override
  State<_AllShops> createState() => _AllShopsState();
}

class _AllShopsState extends State<_AllShops> {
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
    final groups = {
      for (final e in shopsByGroup().entries)
        e.key: [
          for (final s in e.value)
            if (shopMatchesQuery(s, _query)) s
        ],
    }..removeWhere((_, v) => v.isEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SearchField(
          controller: _search,
          hint: 'Search shops',
          onChanged: (v) => setState(() => _query = v),
        ),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text('No shop called "$_query"',
                  style: AppTypography.bodyMedium
                      .copyWith(color: colors.textSecondary)),
            ),
          ),
        for (final e in groups.entries) ...[
          const SizedBox(height: 18),
          Semantics(
            header: true,
            child: Text(e.key.label,
                style: AppTypography.titleMedium
                    .copyWith(color: colors.textPrimary)),
          ),
          const SizedBox(height: 8),
          // Four to a row; each tile keeps the strip's width so names line up.
          LayoutBuilder(builder: (context, box) {
            final tile = (box.maxWidth / 4).floorToDouble();
            return Wrap(
              children: [
                for (final s in e.value)
                  SizedBox(
                    width: tile,
                    child: Center(
                      child: _ShopTile(
                        shop: s,
                        selected: false,
                        onTap: () => Navigator.of(context).pop(s),
                      ),
                    ),
                  ),
              ],
            );
          }),
        ],
      ],
    );
  }
}
