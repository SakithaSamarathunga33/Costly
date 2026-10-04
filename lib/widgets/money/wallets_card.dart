import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../providers/wallet_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../layout/section_header.dart';
import '../../utils/constants.dart';
import '../../utils/wallet_balance.dart';
import '../layout/app_card.dart';
import 'category_icon.dart';
import '../feedback/tappable.dart';
import '../../theme/app_spacing.dart';
import 'money_text.dart';

/// Balance as the wallet rows show it: signed with "−", no "+".
String walletMoney(String symbol, double value) =>
    '${value < 0 ? '− ' : ''}${AppMoneyFormat.currency(symbol, value.abs())}';

/// One row per wallet with its balance. Home shows it under the stat cards
/// once there is more than one wallet; the Wallets screen reuses the rows.
class WalletsCard extends StatelessWidget {
  const WalletsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final wallets = context.watch<WalletProvider>();
    final tx = context.watch<TransactionProvider>();
    final symbol = context.watch<AuthProvider>().currencySymbol;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
      onTap: () => Navigator.pushNamed(context, '/wallets'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: OverlineText('Wallets',
                    style: AppTypography.labelSmall.copyWith(
                        letterSpacing: 1.2, color: colors.textSecondary)),
              ),
              TextButton.icon(
                onPressed: () => Navigator.pushNamed(context, '/transfer'),
                icon: const Icon(Symbols.swap_horiz_rounded, size: 18),
                label: const Text('Transfer'),
              ),
            ],
          ),
          for (final w in wallets.wallets)
            WalletRow(
              name: w.name,
              iconKey: w.icon,
              colorValue: w.color,
              isDefault: w.isDefault,
              balance: walletBalance(
                walletId: w.id,
                isDefault: w.isDefault,
                openingBalance: w.openingBalance,
                txs: tx.allTransactions,
              ),
              currencySymbol: symbol,
            ),
        ],
      ),
    );
  }
}

class WalletRow extends StatelessWidget {
  const WalletRow({
    super.key,
    required this.name,
    required this.iconKey,
    required this.colorValue,
    required this.isDefault,
    required this.balance,
    required this.currencySymbol,
    this.onTap,
    this.onLongPress,
    this.onDelete,
  });

  final String name;
  final String iconKey;
  final int colorValue;
  final bool isDefault;
  final double balance;
  final String currencySymbol;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Shows a visible delete button (and a screen-reader action); long press
  /// alone is not discoverable.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            CategoryIcon(
                icon: getCategoryIcon(iconKey),
                color: Color(colorValue),
                size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLarge
                          .copyWith(color: colors.textPrimary)),
                  if (isDefault) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: colors.surfaceVariant,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text('Default',
                          style: AppTypography.labelSmall
                              .copyWith(color: colors.lavender)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              walletMoney(currencySymbol, balance),
              style: AppTypography.moneyStyle(MoneySize.body)
                  .copyWith(color: colors.textPrimary),
            ),
            if (onDelete != null)
              Tappable(
                label: 'Delete $name',
                radius: AppRadius.full,
                onTap: onDelete,
                child: Icon(Symbols.delete_rounded,
                    size: 20, color: colors.textSecondary),
              ),
          ],
        ),
      ),
    );
  }
}
