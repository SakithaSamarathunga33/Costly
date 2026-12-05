import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../models/wallet_model.dart';
import '../providers/profile_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/sms_inbox_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/attempt_write.dart';
import '../utils/constants.dart';
import '../utils/friendly_error.dart';
import '../utils/top_toast.dart';
import '../utils/wallet_balance.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/inputs/category_editor_sheet.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/bank_logo.dart';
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
      bankLinking: true,
    );
    if (r == null || !context.mounted) return;
    await attemptWrite(
      context,
      () => context.read<WalletProvider>().add(
            userId: context.read<ProfileProvider>().userId,
            name: r.name,
            icon: r.iconKey,
            color: r.colorValue,
            openingBalance: r.amount ?? 0,
            bank: r.bank,
            account: r.account,
          ),
      failure: "Couldn't add the wallet",
    );
    if (r.bank != null && context.mounted) {
      // Alerts from before the link are left for a tap, not booked at once.
      await context.read<SmsInboxProvider>().restampAutoAdd();
    }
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
      bankLinking: true,
      initialBank: w.bank,
      initialAccount: w.account,
    );
    if (r == null || !context.mounted) return;
    await attemptWrite(
      context,
      () => context.read<WalletProvider>().update(w.copyWith(
            name: r.name,
            icon: r.iconKey,
            color: r.colorValue,
            openingBalance: r.amount ?? w.openingBalance,
            bank: r.bank,
            account: r.account,
          )),
      failure: "Couldn't save the wallet",
    );
    final relinked = r.bank != w.bank || r.account != w.account;
    if (relinked && r.bank != null && context.mounted) {
      await context.read<SmsInboxProvider>().restampAutoAdd();
    }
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
    final symbol = context.watch<ProfileProvider>().currencySymbol;
    final total = tx.lifetimeBalance + wallets.totalOpeningBalance;
    final count = wallets.wallets.length;

    return AppScaffold(
      topBar: AppTopBar.standard(
        title: 'Wallets',
        subtitle: 'Manage your accounts and wallets',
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
                  .fetch(context.read<ProfileProvider>().userId),
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                ListView(
                  padding:
                      const EdgeInsets.only(top: 6, bottom: kGlassNavClearance),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Color.alphaBlend(
                            colors.primary
                                .withValues(alpha: colors.isDark ? 0.12 : 0.06),
                            colors.surface),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: colors.border),
                        boxShadow: AppShadows.card(colors),
                      ),
                      child: Row(
                        children: [
                          _tile(colors, Symbols.account_balance_wallet_rounded,
                              colors.lavender),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('TOTAL BALANCE',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelSmall.copyWith(
                                        letterSpacing: 1.2,
                                        color: colors.textSecondary)),
                                const SizedBox(height: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(walletMoney(symbol, total),
                                      style: AppTypography.moneyStyle(
                                              MoneySize.headline)
                                          .copyWith(color: colors.textPrimary)),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                    'Across $count wallet${count == 1 ? '' : 's'}',
                                    style: AppTypography.bodySmall
                                        .copyWith(color: colors.textSecondary)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 8),
                      child: Text('YOUR WALLETS',
                          style: AppTypography.labelSmall.copyWith(
                              letterSpacing: 1.2, color: colors.textSecondary)),
                    ),
                    for (final w in wallets.wallets) ...[
                      _WalletCard(
                        name: w.name,
                        iconKey: w.icon,
                        colorValue: w.color,
                        bank: w.bank,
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
                        onDelete: count > 1 ? () => _delete(context, w) : null,
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 4),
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

/// 44px tinted icon tile, as in Profile's rows.
Widget _tile(AppColors colors, IconData icon, Color tone) => Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: colors.isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Icon(icon, size: 22, color: tone),
    );

/// One wallet as its own card: tone tile, name + Default chip, balance, a
/// visible delete button (long press alone is not discoverable) and a chevron.
class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.name,
    required this.iconKey,
    required this.colorValue,
    required this.isDefault,
    required this.balance,
    required this.currencySymbol,
    required this.onTap,
    required this.onLongPress,
    required this.onDelete,
    this.bank,
  });

  /// Linked bank (`kSmsBanks` key): its logo replaces the icon tile.
  final String? bank;

  final String name;
  final String iconKey;
  final int colorValue;
  final bool isDefault;
  final double balance;
  final String currencySymbol;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = BorderRadius.circular(AppRadius.lg);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: shape,
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: shape,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: shape,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              child: Row(
                children: [
                  if (bank case final b?)
                    BankLogo(bank: b)
                  else
                    _tile(colors, getCategoryIcon(iconKey),
                        colors.categoryTone(Color(colorValue))),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.labelLarge.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary)),
                        if (isDefault)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: colors.primary.withValues(
                                  alpha: colors.isDark ? 0.18 : 0.10),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.full),
                            ),
                            child: Text('Default',
                                style: AppTypography.labelSmall
                                    .copyWith(color: colors.lavender)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        walletMoney(currencySymbol, balance),
                        style: AppTypography.moneyStyle(MoneySize.body)
                            .copyWith(
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary),
                      ),
                    ),
                  ),
                  if (onDelete != null)
                    Tappable(
                      label: 'Delete $name',
                      radius: AppRadius.full,
                      onTap: onDelete,
                      child: Icon(Symbols.delete_rounded,
                          size: 20, color: colors.textSecondary),
                    )
                  else
                    const SizedBox(width: 6),
                  Icon(Symbols.chevron_right_rounded,
                      size: 20, color: colors.textSecondary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
