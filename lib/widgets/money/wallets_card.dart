import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/profile_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../providers/wallet_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../layout/section_header.dart';
import '../../utils/constants.dart';
import '../../utils/wallet_balance.dart';
import '../layout/app_card.dart';
import 'bank_logo.dart';
import 'category_icon.dart';
import 'money_text.dart';

/// Balance as the wallet rows show it: signed with "−", no "+".
String walletMoney(String symbol, double value, {int? decimalDigits}) =>
    '${value < 0 ? '− ' : ''}'
    '${AppMoneyFormat.currency(symbol, value.abs(), decimalDigits: decimalDigits)}';

/// Home's wallets: a header with Transfer, then one card per wallet in a row
/// that scrolls sideways once there are more than two. Up to [maxShown]
/// cards; past that the first three show and a "+N more" card opens the
/// Wallets screen, so the row stays short whatever the count (at most
/// `kMaxWallets`). Shown when there is more than one wallet; a tap on a card
/// opens the Wallets screen.
class WalletsCard extends StatelessWidget {
  const WalletsCard({super.key, this.hidden = false});

  /// Home's eye toggle: masks every balance, like the hero's.
  final bool hidden;

  /// Cards on Home before the rest fold into "+N more".
  static const maxShown = 4;

  @override
  Widget build(BuildContext context) {
    final wallets = context.watch<WalletProvider>().wallets;
    final tx = context.watch<TransactionProvider>();
    final symbol = context.watch<ProfileProvider>().currencySymbol;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          label: 'Wallets',
          trailingText: 'Transfer',
          onTrailingTap: () => Navigator.pushNamed(context, '/transfer'),
        ),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, box) {
          const gap = 12.0;
          // Two share the width; more peek past the edge so the row reads
          // as scrollable.
          final width = wallets.length <= 2
              ? (box.maxWidth - gap) / 2
              : box.maxWidth * 0.44;
          final fold = wallets.length > maxShown;
          final shown = fold ? wallets.take(maxShown - 1) : wallets;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, w) in shown.indexed) ...[
                    if (i > 0) const SizedBox(width: gap),
                    SizedBox(
                      width: width,
                      child: _WalletTile(
                        name: w.name,
                        account: w.account,
                        iconKey: w.icon,
                        colorValue: w.color,
                        bank: w.bank,
                        hidden: hidden,
                        balance: hidden
                            ? '$symbol ••••'
                            : walletMoney(
                                symbol,
                                walletBalance(
                                  walletId: w.id,
                                  isDefault: w.isDefault,
                                  openingBalance: w.openingBalance,
                                  txs: tx.allTransactions,
                                ),
                                // Whole rupees: the tile's text column is under 100px.
                                decimalDigits: 0,
                              ),
                      ),
                    ),
                  ],
                  if (fold) ...[
                    const SizedBox(width: gap),
                    SizedBox(
                      width: width * 0.62,
                      child: _MoreTile(count: wallets.length - shown.length),
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

/// The end of Home's wallet row when there are more than it shows.
class _MoreTile extends StatelessWidget {
  const _MoreTile({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => Navigator.pushNamed(context, '/wallets'),
      child: Semantics(
        button: true,
        label: '$count more wallets, see all',
        excludeSemantics: true,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('+$count more',
                textAlign: TextAlign.center,
                style:
                    AppTypography.labelLarge.copyWith(color: colors.lavender)),
            const SizedBox(height: 2),
            Text('See all',
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall
                    .copyWith(color: colors.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class _WalletTile extends StatelessWidget {
  const _WalletTile({
    required this.name,
    required this.account,
    required this.iconKey,
    required this.colorValue,
    required this.bank,
    required this.balance,
    required this.hidden,
  });

  final bool hidden;

  final String name;
  final String? account;
  final String iconKey;
  final int colorValue;
  final String? bank;
  final String balance;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      onTap: () => Navigator.pushNamed(context, '/wallets'),
      child: Semantics(
        button: true,
        label: '$name${account == null ? '' : ', account ending $account'}, '
            '${hidden ? 'balance hidden' : balance}',
        excludeSemantics: true,
        child: Row(
          children: [
            if (bank case final b?)
              BankLogo(bank: b, size: 36)
            else
              CategoryIcon(
                  icon: getCategoryIcon(iconKey),
                  color: Color(colorValue),
                  size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary)),
                  if (account case final a?)
                    Text('•••• $a',
                        maxLines: 1,
                        style: AppTypography.bodySmall.copyWith(
                            fontSize: 11, color: colors.textSecondary)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(balance,
                        maxLines: 1,
                        style: AppTypography.moneyStyle(MoneySize.title)
                            .copyWith(fontSize: 17, color: colors.textPrimary)),
                  ),
                ],
              ),
            ),
          ],
        ),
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
    this.bank,
  });

  final String name;
  final String iconKey;
  final int colorValue;

  /// Linked bank (`kSmsBanks` key): its logo replaces the icon.
  final String? bank;
  final bool isDefault;
  final double balance;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          if (bank case final b?)
            BankLogo(bank: b, size: 34)
          else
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
        ],
      ),
    );
  }
}
