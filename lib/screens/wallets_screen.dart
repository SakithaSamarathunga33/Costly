import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../models/wallet_model.dart';
import '../providers/auth_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/top_toast.dart';
import '../utils/wallet_balance.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/inputs/category_editor_sheet.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/wallets_card.dart';

/// Every wallet with its balance, the total on top. Tap a row to edit it,
/// long-press to delete (refused for the default wallet or one with rows).
class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final r = await showCategoryEditorSheet(
      context,
      title: 'New wallet',
      submitLabel: 'Add wallet',
      initialIconKey: 'account_balance',
      amountLabel: 'Opening balance',
    );
    if (r == null || !context.mounted) return;
    await context.read<WalletProvider>().add(
          userId: context.read<AuthProvider>().userId,
          name: r.name,
          icon: r.iconKey,
          color: r.colorValue,
          openingBalance: r.amount ?? 0,
        );
  }

  Future<void> _edit(BuildContext context, WalletModel w) async {
    final r = await showCategoryEditorSheet(
      context,
      title: 'Edit wallet',
      submitLabel: 'Save wallet',
      initialName: w.name,
      initialIconKey: w.icon,
      initialColorValue: w.color,
      amountLabel: 'Opening balance',
      initialAmount: w.openingBalance,
    );
    if (r == null || !context.mounted) return;
    await context.read<WalletProvider>().update(w.copyWith(
          name: r.name,
          icon: r.iconKey,
          color: r.colorValue,
          openingBalance: r.amount ?? w.openingBalance,
        ));
  }

  Future<void> _delete(BuildContext context, WalletModel w) async {
    final wallets = context.read<WalletProvider>();
    final tx = context.read<TransactionProvider>();
    final ok = await showConfirmDialog(
      context,
      title: 'Delete "${w.name}"?',
      message: 'Only an empty wallet can be deleted.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final recurring = context.read<RecurringTransactionProvider>();
    final error = await wallets.delete(
      w.id,
      rowCount:
          tx.rowCountForWallet(w.id, defaultId: wallets.defaultWallet.id) +
              recurring.templateCountForWallet(w.id),
    );
    if (!context.mounted) return;
    showTopToast(context, error ?? '"${w.name}" deleted',
        isError: error != null);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final wallets = context.watch<WalletProvider>();
    final tx = context.watch<TransactionProvider>();
    final symbol = context.watch<AuthProvider>().currencySymbol;
    final total = tx.lifetimeBalance + wallets.totalOpeningBalance;

    return AppScaffold(
      topBar: AppTopBar.standard(
        title: 'Wallets',
        actions: [
          IconButton(
            tooltip: 'Transfer',
            icon: Icon(Symbols.swap_horiz_rounded, color: colors.lavender),
            onPressed: () => Navigator.pushNamed(context, '/transfer'),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          ListView(
            padding: const EdgeInsets.only(top: 6, bottom: kGlassNavClearance),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('TOTAL',
                        style: AppTypography.labelSmall.copyWith(
                            letterSpacing: 1.2, color: colors.textSecondary)),
                    const SizedBox(height: 4),
                    Text(walletMoney(symbol, total),
                        style: AppTypography.moneyStyle(MoneySize.headline)
                            .copyWith(color: colors.textPrimary)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                child: Column(
                  children: [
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
                        onTap: () => _edit(context, w),
                        onLongPress:
                            w.isDefault ? null : () => _delete(context, w),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Tap a wallet to edit it. Long-press an empty wallet to delete it.',
                textAlign: TextAlign.center,
                style: AppTypography.bodySmall
                    .copyWith(color: colors.textSecondary),
              ),
            ],
          ),
          Positioned(
            right: 0,
            bottom: 28,
            child: AppFab(label: 'Add wallet', onPressed: () => _add(context)),
          ),
        ],
      ),
    );
  }
}
