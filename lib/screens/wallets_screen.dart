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
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/inputs/category_editor_sheet.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/money/bank_logo.dart';
import '../widgets/money/wallets_card.dart';

/// Every wallet with its balance, the total on top. Tap a row to edit it,
/// long-press to delete (rows move to the default, or to the next wallet
/// when the default itself goes; the last wallet cannot be deleted).
class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  Future<void> _add(BuildContext context) async {
    if (!context.read<WalletProvider>().canAdd) {
      showTopToast(context,
          'You can have up to $kMaxWallets wallets. Delete one to add another.',
          isError: true);
      return;
    }
    final r = await showCategoryEditorSheet(
      context,
      title: 'New wallet',
      submitLabel: 'Add wallet',
      initialIconKey: 'account_balance',
      amountLabel: 'Current balance',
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

  /// The sheet asks what is in the wallet now; its opening balance is set so
  /// the rows already booked to it land exactly there, none of them changed.
  Future<void> _edit(BuildContext context, WalletModel w) async {
    final txs = context.read<TransactionProvider>().allTransactions;
    final r = await showCategoryEditorSheet(
      context,
      title: 'Edit wallet',
      submitLabel: 'Save wallet',
      initialName: w.name,
      initialIconKey: w.icon,
      initialColorValue: w.color,
      amountLabel: 'Current balance',
      initialAmount: walletBalance(
          walletId: w.id,
          isDefault: w.isDefault,
          openingBalance: w.openingBalance,
          txs: txs),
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
            openingBalance: r.amount == null
                ? w.openingBalance
                : openingForBalance(r.amount!, w,
                    context.read<TransactionProvider>().allTransactions),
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
    // Mirrors TransactionProvider.moveWalletRows: a transfer between the two
    // wallets would run from one to itself, so it is deleted, not moved.
    final folded = tx.allTransactions
        .where((t) =>
            t.isTransfer &&
            {t.walletId, t.toWalletId}.containsAll([w.id, target.id]))
        .length;
    double balanceOf(WalletModel x) => walletBalance(
        walletId: x.id,
        isDefault: x.isDefault,
        openingBalance: x.openingBalance,
        txs: tx.allTransactions);
    // What the deleted wallet held leaves the total; the wallet taking its
    // rows keeps its own balance, so wallets can be deleted and added again
    // with what they hold today, every income and expense kept as it is.
    final kept = balanceOf(target);
    final gone = walletMoney(
        context.read<ProfileProvider>().currencySymbol, balanceOf(w));
    final ok = await showConfirmDialog(
      context,
      title: 'Delete "${w.name}"?',
      message: rows == 0
          ? 'Its balance of $gone leaves your total.'
          : 'Its $rows transaction${rows == 1 ? '' : 's'} and templates move to "${target.name}". '
              '${folded == 0 ? '' : '$folded transfer${folded == 1 ? '' : 's'} between them will be deleted. '}'
              'Its balance of $gone leaves your total; "${target.name}" keeps its own.',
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
    // Read back: deleting the default promotes the target, which then also
    // owns the unassigned rows.
    final after = error == null ? wallets.byId(target.id) : null;
    if (after != null) {
      try {
        await wallets.update(after.copyWith(
            openingBalance:
                openingForBalance(kept, after, tx.allTransactions)));
      } catch (e) {
        error = '"${w.name}" deleted, but "${target.name}" now shows its '
            'transactions too. Tap it to set its current balance.';
      }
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
    final failed = wallets.error != null && wallets.wallets.isEmpty;
    final balances = [
      for (final w in wallets.wallets)
        walletBalance(
          walletId: w.id,
          isDefault: w.isDefault,
          openingBalance: w.openingBalance,
          txs: tx.allTransactions,
        ),
    ];

    return AppScaffold(
      aurora: AuroraPageHeader(
        title: 'Wallets',
        figureLabel: 'Total balance',
        figure: failed ? null : walletMoney(symbol, total),
        below: count > 1 ? _ShareBar(balances) : null,
      ),
      bottomNav: failed
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.gutter, 8, AppSpacing.gutter, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Transfer',
                        icon: Symbols.swap_horiz_rounded,
                        onPressed: () =>
                            Navigator.pushNamed(context, '/transfer'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    AppFab(
                        label: 'Add wallet',
                        size: 54,
                        onPressed: () => _add(context)),
                  ],
                ),
              ),
            ),
      body: failed
          ? EmptyState(
              icon: Symbols.error_rounded,
              title: "Couldn't load wallets",
              subtitle: wallets.error,
              actionLabel: 'Retry',
              onAction: () => context
                  .read<WalletProvider>()
                  .fetch(context.read<ProfileProvider>().userId),
            )
          : ListView(
              padding: const EdgeInsets.only(top: 8, bottom: 16),
              children: [
                for (final (i, w) in wallets.wallets.indexed) ...[
                  _WalletCard(
                    wallet: w,
                    balance: balances[i],
                    currencySymbol: symbol,
                    onTap: () => _edit(context, w),
                    onLongPress: () => _delete(context, w),
                    onDelete: count > 1 ? () => _delete(context, w) : null,
                  ),
                  const SizedBox(height: 12),
                ],
                Text(
                  '$count of $kMaxWallets wallets',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMedium
                      .copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  'Tap a wallet to edit it. Delete moves its rows to another wallet.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySmall
                      .copyWith(color: colors.textSecondary),
                ),
              ],
            ),
    );
  }
}

/// How the total is split between the wallets, in their order below: true
/// shares of what they hold. An overdrawn wallet holds nothing to show.
class _ShareBar extends StatelessWidget {
  const _ShareBar(this.balances);

  final List<double> balances;

  @override
  Widget build(BuildContext context) {
    final held = balances.where((b) => b > 0).toList();
    if (held.isEmpty) return const SizedBox.shrink();
    final total = held.fold(0.0, (s, b) => s + b);
    final tone = context.colors.lavender;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.full),
        child: SizedBox(
          height: 10,
          child: Row(children: [
            for (final (i, b) in held.indexed) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                flex: (b / total * 1000).round().clamp(1, 1000),
                child: ColoredBox(
                    color: tone.withValues(alpha: 1 - 0.3 * (i % 3)),
                    child: const SizedBox.expand()),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// 44px tinted icon tile, as in Profile's rows.
Widget _tile(BuildContext context, IconData icon, Color tone) => Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: context.colors.isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Center(
          child: ownPicture(context, icon, 30) ??
              Icon(icon, size: 22, color: tone)),
    );

/// One wallet: bank logo or tone tile, name over its account, the balance
/// over a Default chip, and a visible delete button (long press alone is not
/// discoverable).
class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.wallet,
    required this.balance,
    required this.currencySymbol,
    required this.onTap,
    required this.onLongPress,
    required this.onDelete,
  });

  final WalletModel wallet;
  final double balance;
  final String currencySymbol;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // Past 1.3x text the balance moves under the name, so the name is never
    // squeezed to "M…".
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final account = wallet.account == null
        ? (wallet.bank == null ? null : bankLabel(context, wallet.bank!))
        : '•••• ${wallet.account}';
    final money = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Text(
        walletMoney(currencySymbol, balance),
        style: AppTypography.moneyStyle(MoneySize.body).copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary),
      ),
    );
    final chip = !wallet.isDefault
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color:
                  colors.primary.withValues(alpha: colors.isDark ? 0.18 : 0.10),
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Text('Default',
                style:
                    AppTypography.labelSmall.copyWith(color: colors.lavender)),
          );
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, onDelete == null ? 16 : 4, 16),
          child: Row(
            children: [
              if (wallet.bank case final b?)
                BankLogo(bank: b)
              else
                _tile(context, getCategoryIcon(wallet.icon),
                    colors.categoryTone(Color(wallet.color))),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(wallet.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLarge.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary)),
                    if (account != null) ...[
                      const SizedBox(height: 2),
                      Text(account,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall
                              .copyWith(color: colors.textSecondary)),
                    ],
                    if (stacked) ...[
                      const SizedBox(height: 4),
                      money,
                      if (chip != null) ...[const SizedBox(height: 4), chip],
                    ],
                  ],
                ),
              ),
              if (!stacked) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      money,
                      if (chip != null) ...[const SizedBox(height: 4), chip],
                    ],
                  ),
                ),
              ],
              if (onDelete != null)
                Tappable(
                  label: 'Delete ${wallet.name}',
                  radius: AppRadius.full,
                  onTap: onDelete,
                  child: Icon(Symbols.delete_rounded,
                      size: 20, color: colors.textSecondary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
