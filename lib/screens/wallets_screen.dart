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
import '../utils/friendly_error.dart';
import '../utils/top_toast.dart';
import '../utils/wallet_balance.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/inputs/category_editor_sheet.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/wallets_card.dart';

/// Every wallet with its balance, the total on top. Tap a row to edit it,
/// long-press to delete (rows move to the default, or to the next wallet
/// when the default itself goes; the last wallet cannot be deleted).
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
    final recurring = context.read<RecurringTransactionProvider>();
    final target = wallets.deleteTarget(w.id);
    if (target == null) {
      showTopToast(context, 'Add another wallet first', isError: true);
      return;
    }
    final rows =
        tx.rowCountForWallet(w.id, defaultId: wallets.defaultWallet.id) +
            recurring.templateCountForWallet(w.id);
    final ok = await showConfirmDialog(
      context,
      title: 'Delete "${w.name}"?',
      message: rows == 0
          ? 'Its opening balance goes with it.'
          : 'Its $rows transaction${rows == 1 ? '' : 's'} and templates move to "${target.name}". Its opening balance goes with it.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    // Rows and templates move first; the wallet goes only once both moves
    // went through, so a failure never leaves rows pointing at a dead wallet.
    String? error;
    try {
      await tx.moveWalletRows(w.id, target.id);
      await recurring.moveWalletTemplates(w.id, target.id);
      error = await wallets.delete(w.id);
    } catch (e) {
      error = friendlyError(e, "Couldn't delete the wallet");
    }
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
      body: wallets.error != null && wallets.wallets.isEmpty
          ? EmptyState(
              icon: Symbols.error_rounded,
              title: "Couldn't load wallets",
              subtitle: wallets.error,
              actionLabel: 'Retry',
              onAction: () => context
                  .read<WalletProvider>()
                  .fetch(context.read<AuthProvider>().userId),
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                ListView(
                  padding:
                      const EdgeInsets.only(top: 6, bottom: kGlassNavClearance),
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('TOTAL',
                              style: AppTypography.labelSmall.copyWith(
                                  letterSpacing: 1.2,
                                  color: colors.textSecondary)),
                          const SizedBox(height: 4),
                          Text(walletMoney(symbol, total),
                              style:
                                  AppTypography.moneyStyle(MoneySize.headline)
                                      .copyWith(color: colors.textPrimary)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    AppCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 6),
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
                              onLongPress: () => _delete(context, w),
                              onDelete: wallets.wallets.length > 1
                                  ? () => _delete(context, w)
                                  : null,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Tap a wallet to edit it. Delete moves its rows to another wallet.',
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
                Positioned(
                  right: 0,
                  bottom: 28,
                  child: AppFab(
                      label: 'Add wallet', onPressed: () => _add(context)),
                ),
              ],
            ),
    );
  }
}
