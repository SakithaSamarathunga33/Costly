import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/custom_bank.dart';
import '../../providers/bank_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../utils/constants.dart' show pictureImage;
import '../../utils/sms_parser.dart' show kSmsBanks;

/// Bank marks from each bank's own site or app, keyed like `kSmsBanks`. Banks
/// without a usable icon show their initials instead.
const Map<String, String> kBankLogos = {
  'BOC': 'assets/images/banks/boc.png',
  'HNB': 'assets/images/banks/hnb.png',
  'PABC': 'assets/images/banks/pabc.jpg',
  'COMBANK': 'assets/images/banks/combank.png',
  'SAMPATH': 'assets/images/banks/sampath.png',
  'PEOPLES': 'assets/images/banks/peoples.png',
  'NSB': 'assets/images/banks/nsb.png',
  'NDB': 'assets/images/banks/ndb.png',
  'NTB': 'assets/images/banks/ntb.png',
  'SCB': 'assets/images/banks/scb.png',
  'SEYLAN': 'assets/images/banks/seylan.png',
  'DFCC': 'assets/images/banks/dfcc.png',
  'HSBC': 'assets/images/banks/hsbc.png',
  'AMANA': 'assets/images/banks/amana.png',
  'UNIONB': 'assets/images/banks/unionb.png',
  'FRIMI': 'assets/images/banks/frimi.png',
};

/// What to call the bank a wallet is linked to: a built-in one, or one of the
/// user's own.
String bankLabel(BuildContext context, String key) =>
    kSmsBanks[key] ?? _own(context, key)?.name ?? 'Bank';

CustomBank? _own(BuildContext context, String key) =>
    // Null where no banks are provided (previews, small tests).
    isCustomBank(key) ? context.watch<BankProvider?>()?.byId(key) : null;

/// The mark of the bank [bank]: a `kSmsBanks` key or a `CustomBank` id.
class BankLogo extends StatelessWidget {
  const BankLogo({super.key, required this.bank, this.size = 44});

  final String bank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final own = _own(context, bank);
    return BankMark(
      name: own?.name ?? (isCustomBank(bank) ? 'Bank' : bank),
      logo: own?.logo,
      asset: kBankLogos[bank],
      size: size,
    );
  }
}

/// A bank's logo on a white rounded tile: a bundled [asset], the user's own
/// [logo] picture, or else the [name]'s initials. Logos are often wide
/// wordmarks (HNB), so they are fitted whole, never cropped.
class BankMark extends StatelessWidget {
  const BankMark(
      {super.key, required this.name, this.logo, this.asset, this.size = 44});

  final String name;
  final String? logo;
  final String? asset;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final picture = asset != null
        ? Image.asset(asset!,
            fit: BoxFit.contain,
            cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round())
        : logo != null
            ? pictureImage(context, logo!, size * 0.8)
            : null;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(picture == null ? 0 : size * 0.1),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: picture == null ? colors.surfaceVariant : Colors.white,
          borderRadius: BorderRadius.circular(size * 0.318),
          border: Border.all(color: colors.border),
        ),
        child: picture ??
            FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  bankInitials(name),
                  style: AppTypography.labelLarge.copyWith(
                      color: colors.textPrimary, fontWeight: FontWeight.w700),
                ),
              ),
            ),
      ),
    );
  }
}

/// "CARGILLS" is CAR, "Bank of Kandy" is BOK: what fits a small tile.
@visibleForTesting
String bankInitials(String name) {
  final words = name.trim().split(RegExp(r'\s+'));
  if (words.length > 1) {
    return words
        .take(3)
        .map((w) => String.fromCharCode(w.runes.first))
        .join()
        .toUpperCase();
  }
  final runes = name.trim().runes;
  return String.fromCharCodes(runes.take(runes.length > 4 ? 3 : 4))
      .toUpperCase();
}
