import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../utils/shops.dart';

/// Shops with a usable mark in `assets/images/shops/` (each brand's own site
/// icon, 192px). Others, and every shop outside the GitHub build, show
/// [shopTileLabel] on the brand colour.
const Set<String> kShopLogos = {
  'abans', 'ceb', 'ceypetco', 'chatgpt', 'claude', 'daraz', 'dialog', //
  'google', 'keells', 'kfc',
  'lanka_ioc', 'netflix', 'nwsdb', 'pickme', 'pizza_hut', 'singer',
  'slt_mobitel', 'uber', 'uber_eats', 'youtube',
};

/// Brand marks are other companies' trademarks: only the sideloaded GitHub
/// APK bundles them (the asset folder is flavour-scoped in pubspec.yaml), so
/// the Play build has nothing to flag.
bool get showShopLogos => appFlavor == 'github';

/// What a name tile says: a short name whole (KFC, CEB, Uber), otherwise
/// the initials of up to two words (Cargills Food City → CF).
String shopTileLabel(Shop shop) {
  if (shop.name.length <= 4) return shop.name.toUpperCase();
  final words = shop.name
      .split(RegExp(r"[^A-Za-z]+"))
      .where((w) => w.isNotEmpty && w != 's');
  return words.take(2).map((w) => w[0].toUpperCase()).join();
}

/// Black or white, whichever reads better on [brand] (the larger WCAG
/// contrast), so every name tile reaches 4.5:1.
Color shopTileInk(Color brand) {
  final l = brand.computeLuminance();
  final onWhite = 1.05 / (l + 0.05);
  final onBlack = (l + 0.05) / 0.05;
  return onBlack >= onWhite ? Colors.black : Colors.white;
}

/// A shop's mark in the row-icon slot: the logo on a white rounded tile, or
/// the brand colour with [shopTileLabel]. Decorative: the row's own label
/// already names the shop.
class ShopLogo extends StatelessWidget {
  const ShopLogo({super.key, required this.shop, this.size = 44});

  final Shop shop;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(size * 0.318);
    final logo = showShopLogos && kShopLogos.contains(shop.key);
    if (!logo) return _nameTile(radius);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: radius,
          border: Border.all(color: colors.border),
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Image.asset(
            'assets/images/shops/${shop.key}.png',
            fit: BoxFit.contain,
            cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
            // A missing file (a build without the flavour's assets) falls
            // back to the name tile instead of an empty white square.
            errorBuilder: (_, __, ___) => _nameTile(radius),
          ),
        ),
      ),
    );
  }

  Widget _nameTile(BorderRadius radius) {
    final brand = Color(shop.color);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        padding: EdgeInsets.all(size * 0.14),
        decoration: BoxDecoration(color: brand, borderRadius: radius),
        child: FittedBox(
          child: Text(
            shopTileLabel(shop),
            style: AppTypography.labelLarge.copyWith(
                color: shopTileInk(brand), fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}
