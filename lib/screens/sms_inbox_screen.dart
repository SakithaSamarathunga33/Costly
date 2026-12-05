import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../models/sms_item.dart';
import '../providers/profile_provider.dart';
import '../providers/sms_inbox_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/attempt_write.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/bank_logo.dart';
import '../widgets/money/money_text.dart';
import '../widgets/transactions/transaction_form.dart'
    show TransactionFormResult;

/// `/sms_inbox`: the switch for reading bank SMS, and the transactions found
/// in them. Add opens the normal add sheet already filled in; swipe ignores.
class SmsInboxScreen extends StatelessWidget {
  const SmsInboxScreen({super.key});

  // These run with the screen's context: a row's own is gone once it leaves
  // the list (ignore) or is rebuilt behind the sheet (add), and the toast
  // needs a context inside the overlay.
  Future<void> _add(BuildContext context, SmsItem item) async {
    final inbox = context.read<SmsInboxProvider>();
    final home = context.read<ProfileProvider>().userCurrency;
    final walletId = await inbox.walletFor(item);
    if (!context.mounted) return;
    final result = await Navigator.pushNamed(context, '/add_expense',
        arguments: item.toDraft(walletId: walletId, homeCurrency: home));
    if (result is! TransactionFormResult) return;
    await inbox.rememberWallet(item, result.walletId);
    if (!context.mounted) return;
    await attemptWrite(context, () => inbox.markAdded(item.id),
        failure: "Added, but couldn't clear it from this list");
  }

  /// Writes first and reports whether it worked, so a swipe only completes
  /// once the item is really ignored (a failed write snaps the row back).
  Future<bool> _ignore(BuildContext context, SmsItem item) async {
    final inbox = context.read<SmsInboxProvider>();
    final ok = await attemptWrite(context, () => inbox.ignore(item.id),
        failure: "Couldn't ignore it");
    if (ok && context.mounted) {
      showTopToast(context, 'Ignored',
          kind: ToastKind.info, onUndo: () => inbox.restore(item.id));
    }
    return ok;
  }

  /// For someone who already entered these by hand: clears the backlog so
  /// only alerts arriving from now on show up. One Undo brings all back.
  Future<void> _ignoreAll(BuildContext context, int count) async {
    final inbox = context.read<SmsInboxProvider>();
    final sure = await showConfirmDialog(
      context,
      title: 'Ignore all $count?',
      message: 'Use this if you already added these yourself. New bank '
          'alerts will still show up here.',
      confirmLabel: 'Ignore all',
      icon: Symbols.done_all_rounded,
    );
    if (!sure || !context.mounted) return;
    var ids = const <String>[];
    final ok = await attemptWrite(
        context, () async => ids = await inbox.ignoreAll(),
        failure: "Couldn't ignore them");
    if (ok && context.mounted) {
      showTopToast(context, 'Ignored ${ids.length}',
          kind: ToastKind.info, onUndo: () => inbox.restoreAll(ids));
    }
  }

  @override
  Widget build(BuildContext context) {
    final inbox = context.watch<SmsInboxProvider>();
    final pending = inbox.pending;
    final header = [
      const _SwitchCard(),
      if (inbox.error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(inbox.error!,
              style: AppTypography.bodySmall
                  .copyWith(color: context.colors.danger)),
        ),
      if (inbox.enabled && pending.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 32),
          child: EmptyState(
            icon: Symbols.done_all_rounded,
            title: 'All caught up',
            subtitle: 'New bank alerts appear here when you open Costly',
          ),
        ),
      if (pending.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 18, left: 4),
          child: Row(
            children: [
              Expanded(
                child: Text('${pending.length} to review',
                    style: AppTypography.labelLarge
                        .copyWith(color: context.colors.textSecondary)),
              ),
              TextButton.icon(
                onPressed: () => _ignoreAll(context, pending.length),
                icon: const Icon(Symbols.done_all_rounded, size: 18),
                label: const Text('Ignore all'),
              ),
            ],
          ),
        ),
    ];
    return AppScaffold(
      topBar: const AppTopBar.standard(
        title: 'From bank SMS',
        subtitle: 'Transactions found in your bank alerts',
      ),
      // Lazy: a flood of spoofed alerts must not build thousands of rows.
      body: ListView.builder(
        padding: const EdgeInsets.only(top: 6, bottom: kGlassNavClearance),
        itemCount: header.length + pending.length,
        itemBuilder: (_, i) {
          if (i < header.length) return header[i];
          final item = pending[i - header.length];
          return Padding(
            key: ValueKey(item.id),
            padding: const EdgeInsets.only(top: 12),
            child: _ItemRow(
              item: item,
              onAdd: () => _add(context, item),
              onIgnore: () => _ignore(context, item),
            ),
          );
        },
      ),
    );
  }
}

class _SwitchCard extends StatelessWidget {
  const _SwitchCard();

  Future<void> _toggle(BuildContext context, bool on) async {
    final inbox = context.read<SmsInboxProvider>();
    if (!on) return inbox.disable();
    final granted = await inbox.enable();
    if (!granted && context.mounted) {
      showTopToast(context, 'Costly needs SMS access to find bank alerts',
          kind: ToastKind.warning);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final inbox = context.watch<SmsInboxProvider>();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Text('Read bank SMS',
                      style: AppTypography.titleMedium
                          .copyWith(color: colors.textPrimary)),
                ),
                Switch(
                  value: inbox.enabled,
                  // Waits while Android's permission prompt is open.
                  onChanged:
                      inbox.requesting ? null : (on) => _toggle(context, on),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              'When you open Costly it looks for alerts from banks such as '
              'BOC, HNB and Pan Asia. Messages never leave this phone, and '
              'only the amount, place and date are kept. Nothing is added '
              'until you tap Add, unless you turn on adding below.',
              style: AppTypography.bodySmall
                  .copyWith(color: colors.textSecondary, height: 1.4),
            ),
          ),
          if (inbox.enabled) const _AutoAddSection(),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow(
      {required this.item, required this.onAdd, required this.onIgnore});

  final SmsItem item;
  final VoidCallback onAdd;
  final Future<bool> Function() onIgnore;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final profile = context.watch<ProfileProvider>();
    final duplicate = alreadyBooked(
        item, context.watch<TransactionProvider>().allTransactions);
    final symbol = item.currency == profile.userCurrency
        ? profile.currencySymbol
        : '${item.currency} ';
    final income = item.type == 'income';
    final when = DateFormat('d MMM, h:mm a').format(item.date);
    final account = item.account == null ? '' : ' ·••${item.account}';

    return Dismissible(
      key: ValueKey('dismiss_${item.id}'),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => onIgnore(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: colors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Symbols.visibility_off_rounded, color: colors.textSecondary),
          const SizedBox(width: 8),
          Text('Ignore',
              style: AppTypography.labelLarge
                  .copyWith(color: colors.textSecondary)),
        ]),
      ),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Tappable(
          label: '${item.title}, ${MoneyText.spoken(
            income ? MoneyType.income : MoneyType.expense,
            item.amount,
            symbol,
          )}, ${item.bankName}, $when. Add',
          onTap: onAdd,
          customActions: {
            const CustomSemanticsAction(label: 'Ignore'): () => onIgnore(),
          },
          child: Row(
            children: [
              BankLogo(bank: item.bank),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyLarge.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text('${item.bankName}$account · $when',
                        maxLines: 2,
                        style: AppTypography.bodySmall
                            .copyWith(color: colors.textSecondary)),
                    if (duplicate)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(children: [
                          Icon(Symbols.content_copy_rounded,
                              size: 14, color: colors.gold),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text('Looks already added',
                                style: AppTypography.labelSmall
                                    .copyWith(color: colors.gold)),
                          ),
                        ]),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Big amounts at large text shrink instead of overflowing.
              ConstrainedBox(
                constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.38),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      MoneyText(
                        amount: item.amount,
                        type: income ? MoneyType.income : MoneyType.expense,
                        currencySymbol: symbol,
                      ),
                      const SizedBox(height: 4),
                      Text('Add',
                          style: AppTypography.labelLarge
                              .copyWith(color: colors.lavender)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Add automatically to linked wallets": off by default. Explains what it
/// books and what still waits here, and points to Wallets when no wallet is
/// linked to a bank yet (then the switch would do nothing).
class _AutoAddSection extends StatelessWidget {
  const _AutoAddSection();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final inbox = context.watch<SmsInboxProvider>();
    final linked = context
        .watch<WalletProvider>()
        .wallets
        .where((w) => w.bank != null)
        .toList();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(color: colors.border, height: 1),
          const SizedBox(height: 4),
          MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Text('Add automatically to linked wallets',
                      style: AppTypography.bodyLarge.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600)),
                ),
                Switch(
                  value: inbox.autoAdd,
                  // Nothing to add to until a wallet is linked to a bank.
                  onChanged: linked.isEmpty && !inbox.autoAdd
                      ? null
                      : (on) => inbox.setAutoAdd(on),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              linked.isEmpty
                  ? 'No wallet is linked to a bank yet. Edit a wallet and pick '
                      'its bank to use this.'
                  : 'New alerts from ${linked.map((w) => w.name).join(', ')} '
                      'are added to that wallet as they arrive, tagged #sms, '
                      'and you get a notification. Alerts from before you '
                      'turned this on, over Rs 100,000, in another currency, '
                      'or that look already added still wait here. SMS can '
                      'be faked, so check #sms in Activity now and then.',
              style: AppTypography.bodySmall
                  .copyWith(color: colors.textSecondary, height: 1.4),
            ),
          ),
          if (linked.isEmpty)
            TextButton.icon(
              onPressed: () => Navigator.pushNamed(context, '/wallets'),
              icon:
                  const Icon(Symbols.account_balance_wallet_rounded, size: 18),
              label: const Text('Link a wallet'),
            ),
        ],
      ),
    );
  }
}
