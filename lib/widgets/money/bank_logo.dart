import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Bank marks from each bank's own site icon, keyed like `kSmsBanks`. Banks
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
};

/// A bank's mark on a white rounded tile. Logos are often wide wordmarks
/// (HNB), so they are fitted whole, never cropped.
class BankLogo extends StatelessWidget {
  const BankLogo({super.key, required this.bank, this.size = 44});

  final String bank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(size * 0.318);
    final asset = kBankLogos[bank];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(asset == null ? 0 : size * 0.1),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: asset == null ? colors.surfaceVariant : Colors.white,
          borderRadius: radius,
          border: Border.all(color: colors.border),
        ),
        child: asset != null
            ? Image.asset(asset,
                fit: BoxFit.contain,
                cacheWidth:
                    (size * MediaQuery.devicePixelRatioOf(context)).round())
            : FittedBox(
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    bank.length > 4 ? bank.substring(0, 3) : bank,
                    style: AppTypography.labelLarge.copyWith(
                        color: colors.textPrimary, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
      ),
    );
  }
}
