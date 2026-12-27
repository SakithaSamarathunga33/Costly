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
import '../utils/fx_rates.dart';
import '../widgets/inputs/fx_rate_sheet.dart';
import '../utils/shops.dart';
import '../utils/sms_auto_add.dart';
import '../utils/sms_parser.dart' show kSmsBanks;
import '../services/notification_service.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/inputs/app_switch.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/money/bank_logo.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/shop_logo.dart';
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
    if (item.currency == home &&
        await _bookedAsTransfer(context, item, walletId)) {
      return;
    }
    if (!context.mounted) return;
    var foreign = item.foreignCharge(home);
    if (foreign != null) {
      // Asked once per currency, then remembered; the sheet can change it.
      final rate = await FxRates.load(foreign.currency, home) ??
          (context.mounted ? await askFxRate(context, foreign) : null);
      if (rate == null) return;
      foreign = foreign.withRate(rate);
    }
    if (!context.mounted) return;
    final result = await Navigator.pushNamed(context, '/add_expense',
        arguments: SmsDraft(
            item.toDraft(
                walletId: walletId, homeCurrency: home, rate: foreign?.rate),
            foreign: foreign));
    if (result is! TransactionFormResult) return;
    await inbox.rememberWallet(item, result.walletId);
    if (!context.mounted) return;
    await attemptWrite(context, () => inbox.markAdded(item.id),
        failure: "Added, but couldn't clear it from this list");
  }

  /// A debit at one of the user's wallets with a same-day credit of the same
  /// amount at another (pending here or already added) is their own money
  /// moving. Offers to book it as one transfer; true once that is done.
  Future<bool> _bookedAsTransfer(
      BuildContext context, SmsItem item, String? rememberedWallet) async {
    final inbox = context.read<SmsInboxProvider>();
    final tx = context.read<TransactionProvider>();
    final wallets = context.read<WalletProvider>();
    final own = walletForAlert(item, wallets.wallets)?.id ?? rememberedWallet;
    if (own == null) return false;
    // Already entered (a transfer typed in by hand covers both alerts): no
    // second transfer; the row's "may be a duplicate" note already says so.
    final booked = bookedIndexOf(tx);
    if (booked.contains(item)) return false;
    final match = transferMatch(item, own,
        pending: inbox.pending.where((p) => !booked.contains(p)),
        wallets: wallets.wallets,
        booked: tx.allTransactions);
    if (match == null) return false;
    final from = wallets.byId(match.from)?.name ?? 'one wallet';
    final to = wallets.byId(match.to)?.name ?? 'another';
    final sure = await showConfirmDialog(
      context,
      title: 'Move between your wallets?',
      message: 'This looks like money moved from $from to $to. Book it as '
          "one transfer, so it isn't counted as spending or income.",
      confirmLabel: 'Book as transfer',
      cancelLabel: item.type == 'income' ? 'Add as income' : 'Add as expense',
      icon: Symbols.swap_horiz_rounded,
    );
    if (!sure || !context.mounted) return false;
    final userId = context.read<ProfileProvider>().userId;
    final ok = await attemptWrite(context, () async {
      if (!await bookTransfer(item, match,
          tx: tx, inbox: inbox, userId: userId)) {
        throw StateError(tx.error ?? 'transfer not saved');
      }
    }, failure: "Couldn't book the transfer");
    if (ok && context.mounted) {
      showTopToast(context, 'Booked as a transfer', kind: ToastKind.success);
    }
    return true;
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
    final colors = context.colors;
    final inbox = context.watch<SmsInboxProvider>();
    final pending = inbox.pending;
    // One lookup set per change of the transactions, shared by every row.
    final booked = bookedIndexOf(context.watch<TransactionProvider>());
    return AppScaffold(
      aurora: const AuroraPageHeader(
        title: 'From bank SMS',
        subtitle: 'Read on this phone, never sent anywhere',
      ),
      body: CustomScrollView(
        slivers: [
          SliverList.list(children: [
            const SizedBox(height: 4),
            const _SwitchCard(),
            if (inbox.error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(inbox.error!,
                    style:
                        AppTypography.bodySmall.copyWith(color: colors.danger)),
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
          ]),
          if (pending.isNotEmpty) ...[
            const SliverToBoxAdapter(child: SizedBox(height: 18)),
            SliverToBoxAdapter(
              child: _ReviewHeader(
                count: pending.length,
                onIgnoreAll: () => _ignoreAll(context, pending.length),
              ),
            ),
            // Straight on the page. Lazy: a flood of spoofed alerts must not
            // build thousands of rows.
            SliverList.builder(
              itemCount: pending.length,
              itemBuilder: (_, i) {
                final item = pending[i];
                return Column(
                  key: ValueKey(item.id),
                  children: [
                    if (i > 0)
                      Divider(
                          height: 1,
                          thickness: 1,
                          indent: 56,
                          color: colors.border),
                    _ItemRow(
                      item: item,
                      duplicate: booked.contains(item),
                      onAdd: () => _add(context, item),
                      onIgnore: () => _ignore(context, item),
                    ),
                  ],
                );
              },
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: kGlassNavClearance)),
        ],
      ),
    );
  }
}

/// Above the alerts: how many wait, and Ignore all once there are two.
class _ReviewHeader extends StatelessWidget {
  const _ReviewHeader({required this.count, required this.onIgnoreAll});

  final int count;
  final VoidCallback onIgnoreAll;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      width: double.infinity,
      // At 2x text "Ignore all" drops to its own line.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            header: true,
            child: Text('$count to review',
                style: AppTypography.titleMedium
                    .copyWith(color: colors.textPrimary)),
          ),
          if (count > 1)
            Tappable(
              label: 'Ignore all',
              minSize: 44,
              radius: AppRadius.sm,
              onTap: onIgnoreAll,
              child: Text('Ignore all',
                  style: AppTypography.labelLarge
                      .copyWith(color: colors.lavender)),
            ),
        ],
      ),
    );
  }
}

class _SwitchCard extends StatelessWidget {
  const _SwitchCard();

  void _explain(BuildContext context) {
    final currency = context.read<ProfileProvider>().userCurrency;
    final limit = '$currency '
        '${NumberFormat.decimalPattern().format(autoAddCeiling(currency))}';
    showAppBottomSheet<void>(
      context,
      title: 'How this works',
      child: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final text in [
              'Costly looks for bank alerts when you open it. Messages never '
                  'leave this phone, and only the amount, place and date are '
                  'kept.',
              'Add automatically books new alerts into the wallet linked to '
                  'that bank as they arrive, tagged #sms, and you get a '
                  'notification.',
              'Alerts from before you turned it on, over $limit, in another '
                  'currency, or that look already added still wait for you.',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(text,
                    style: AppTypography.bodyMedium
                        .copyWith(color: context.colors.textPrimary)),
              ),
          ],
        ),
      ),
    );
  }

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
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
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
                AppSwitch(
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
              'Finds alerts from Sri Lankan banks such as BOC, HNB, Commercial '
              'Bank and Pan Asia. Nothing is added until you tap Add.',
              style: AppTypography.bodySmall
                  .copyWith(color: colors.textSecondary, height: 1.4),
            ),
          ),
          if (inbox.enabled) const _AutoAddSection(),
          Tappable(
            label: 'How this works',
            minSize: 44,
            radius: AppRadius.sm,
            onTap: () => _explain(context),
            child: Text('How this works',
                style:
                    AppTypography.labelMedium.copyWith(color: colors.lavender)),
          ),
        ],
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.duplicate,
    required this.onAdd,
    required this.onIgnore,
  });

  final SmsItem item;

  /// Looks already entered by hand (same type, day and amount).
  final bool duplicate;
  final VoidCallback onAdd;
  final Future<bool> Function() onIgnore;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final profile = context.watch<ProfileProvider>();
    final symbol = item.currency == profile.userCurrency
        ? profile.currencySymbol
        : '${item.currency} ';
    final income = item.type == 'income';
    final shop = income ? null : shopForTitle(item.title);
    final when = DateFormat('d MMM, h:mm a').format(item.date);
    final account = item.account == null
        ? ''
        : ' · ${item.card ? 'card ' : ''}••${item.account}';

    // Keeps the row inside its own line mid-swipe.
    return ClipRect(
      child: Dismissible(
        key: ValueKey('dismiss_${item.id}'),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) => onIgnore(),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          color: colors.surfaceVariant,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Symbols.visibility_off_rounded, color: colors.textSecondary),
            const SizedBox(width: 8),
            Text('Ignore',
                style: AppTypography.labelLarge
                    .copyWith(color: colors.textSecondary)),
          ]),
        ),
        child: Tappable(
          label: '${item.title}, ${MoneyText.spoken(
            income ? MoneyType.income : MoneyType.expense,
            item.amount,
            symbol,
          )}, ${item.bankName}, $when${duplicate ? ', looks already added' : ''}. Add',
          onTap: onAdd,
          customActions: {
            const CustomSemanticsAction(label: 'Ignore'): () => onIgnore(),
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                // A known shop shows its mark; the bank is in the line below.
                if (shop != null)
                  ShopLogo(shop: shop)
                else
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
                        const SizedBox(height: 6),
                        // Drawn only: the whole row is the Add target.
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                          child: Text('Add',
                              style: AppTypography.labelLarge
                                  .copyWith(color: colors.onPrimary)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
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
        .where((w) => kSmsBanks.containsKey(w.bank))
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
                AppSwitch(
                  value: inbox.autoAdd,
                  // Nothing to add to until a wallet is linked to a bank.
                  onChanged: linked.isEmpty && !inbox.autoAdd
                      ? null
                      : (on) async {
                          if (!on) return inbox.setAutoAdd(false);
                          final ok = await inbox.turnOnAutoAdd(
                              askNotifications:
                                  NotificationService().requestPermission);
                          if (!ok && context.mounted) {
                            showTopToast(
                                context,
                                'Allow notifications for Costly first: '
                                'each automatic booking is announced',
                                isError: true);
                          }
                        },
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
                  : 'To ${linked.map((w) => w.name).join(', ')}, tagged #sms. '
                      'SMS can be faked, so check them in Activity now and '
                      'then.',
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
