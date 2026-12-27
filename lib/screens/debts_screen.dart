import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/profile_provider.dart';
import '../providers/debt_provider.dart';
import '../models/debt_model.dart';
import 'debt_forms.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/attempt_write.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/layout/open_list.dart';
import '../widgets/layout/sky_marks.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/progress/progress_ring.dart';
import '../widgets/money/money_text.dart';
import 'package:material_symbols_icons/symbols.dart';

class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key, this.initialTab = 'owed_by_me'});

  /// 'owed_by_me', 'owed_to_me' or 'paylater'.
  final String initialTab;

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  late String _tab = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DebtProvider>();
    final auth = context.watch<ProfileProvider>();
    final symbol = auth.currencySymbol;
    final list = provider.debts
        .where((d) => _tab == 'paylater'
            ? d.isPayLater
            : d.debtType == _tab && !d.isPayLater)
        .toList();

    // The header is about one direction: what is owed to the user on that
    // tab, what they owe on the others. Never summed.
    final toMe = _tab == 'owed_to_me';
    final side =
        provider.debts.where((d) => (d.debtType == 'owed_to_me') == toMe);
    // The ring in the sky: how much of it all is paid back.
    final total = side.fold(0.0, (s, d) => s + d.totalAmount);
    final paid = side.fold(0.0, (s, d) => s + d.paidAmount);
    String money(double v) =>
        AppMoneyFormat.currency(symbol, v, decimalDigits: 0);
    final other = toMe ? provider.totalOwedByMe : provider.totalOwedToMe;

    return AppScaffold(
      sky: EclipseRing(paid: total > 0 ? paid / total : 1),
      aurora: AuroraPageHeader(
        title: 'Debts & loans',
        // Clear of the ring.
        room: 0.66,
        // No figure until the debts are in: "0" would read as a real total.
        figure: provider.isLoading && provider.debts.isEmpty
            ? null
            : money(toMe ? provider.totalOwedToMe : provider.totalOwedByMe),
        figureCaption: toMe ? 'still owed to you' : 'still to pay',
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          provider.isLoading && provider.debts.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.only(top: 6, bottom: 110),
                  children: [
                    SegmentedToggle<String>(
                      options: const [
                        SegmentOption('owed_by_me', 'I owe'),
                        SegmentOption('owed_to_me', 'Owed to me'),
                        SegmentOption('paylater', 'Pay later'),
                      ],
                      value: _tab,
                      filled: true,
                      onChanged: (v) => setState(() => _tab = v),
                    ),
                    const SizedBox(height: 8),
                    if (list.isEmpty)
                      EmptyState(
                        icon: _tab == 'paylater'
                            ? Symbols.credit_card_rounded
                            : Symbols.handshake_rounded,
                        title: _tab == 'paylater'
                            ? 'No pay-later plans.'
                            : 'No debts recorded.',
                        subtitle: switch (_tab) {
                          'owed_by_me' => 'Nothing you owe right now',
                          'owed_to_me' => 'Nobody owes you right now',
                          _ => 'Koko, Mintpay and Payzy purchases go here. '
                              'Costly is not affiliated with them.',
                        },
                        actionLabel:
                            _tab == 'paylater' ? 'Add plan' : 'Add debt',
                        onAction: () => _showAddSheet(context, auth.userId),
                      )
                    else
                      OpenList(indent: 66, children: [
                        for (final debt in list)
                          _DebtRow(
                            debt: debt,
                            symbol: symbol,
                            onPayment: () => debt.isPayLater
                                ? _payInstallment(context, debt, auth.userId)
                                : _showPaymentSheet(context, debt, symbol),
                            onDelete: () async {
                              final ok = await showConfirmDialog(
                                context,
                                title: 'Delete "${debt.name}"?',
                                message: "This can't be undone.",
                                confirmLabel: 'Delete',
                                destructive: true,
                              );
                              if (!ok || !context.mounted) return;
                              final deleted = await attemptWrite(
                                context,
                                () => provider.deleteDebt(debt.id),
                                failure: "Couldn't delete ${debt.name}",
                              );
                              if (deleted && context.mounted) {
                                showTopToast(context, '${debt.name} deleted');
                              }
                            },
                          ),
                      ]),
                    // The other direction, so it is not missed from here.
                    if (other > 0) ...[
                      const SizedBox(height: 16),
                      Text(
                          '${toMe ? 'You owe' : 'Owed to you'}: ${money(other)}',
                          style: AppTypography.bodyMedium.copyWith(
                              color: context.colors.textSecondary,
                              fontFeatures: AppTypography.tabular)),
                    ],
                  ],
                ),
          Positioned(
            right: 0,
            bottom: 24,
            child: AppFab(
                label: _tab == 'paylater'
                    ? 'Add pay-later plan'
                    : 'Add debt or loan',
                onPressed: () => _showAddSheet(context, auth.userId)),
          ),
        ],
      ),
    );
  }

  void _showAddSheet(BuildContext context, String userId) {
    if (_tab == 'paylater') {
      showAppBottomSheet<void>(
        context,
        title: 'Add pay-later plan',
        subtitle: 'Each installment is booked as an expense when marked paid',
        child: AddPayLaterForm(userId: userId),
      );
      return;
    }
    showAppBottomSheet<void>(
      context,
      title: 'Add debt or loan',
      child: AddDebtForm(userId: userId, initialType: _tab),
    );
  }

  Future<void> _payInstallment(
      BuildContext context, DebtModel debt, String userId) async {
    final n = debt.paidInstallments + 1;
    final symbol = context.read<ProfileProvider>().currencySymbol;
    final ok = await showConfirmDialog(
      context,
      title: 'Mark installment $n of ${debt.installments} paid?',
      message:
          'Adds a ${AppMoneyFormat.currency(symbol, debt.nextInstallmentAmount)} ${debt.category} expense dated today.',
      confirmLabel: 'Mark paid',
    );
    if (!ok || !context.mounted) return;
    final booked = await bookInstallment(context, debt, userId);
    if (booked && context.mounted) {
      showTopToast(context, 'Installment $n paid');
    }
  }

  void _showPaymentSheet(BuildContext context, DebtModel debt, String symbol) {
    showAppBottomSheet<void>(
      context,
      title: 'Record payment',
      subtitle:
          '${debt.name} · ${AppMoneyFormat.currency(symbol, debt.remainingAmount)} remaining',
      child: PaymentForm(debt: debt, symbol: symbol),
    );
  }
}

/// Short due date: the year only when it is not this one.
String _shortDate(DateTime d) =>
    DateFormat(d.year == DateTime.now().year ? 'd MMM' : 'd MMM yyyy')
        .format(d);

/// One debt or pay-later plan: a ring of the share paid around who it is
/// with, the name, what is left, the due line and its action.
class _DebtRow extends StatelessWidget {
  final DebtModel debt;
  final String symbol;
  final VoidCallback onPayment;
  final VoidCallback onDelete;

  const _DebtRow({
    required this.debt,
    required this.symbol,
    required this.onPayment,
    required this.onDelete,
  });

  String get _initials {
    final parts = debt.person
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final settled = debt.isSettled;
    final due = debt.nextDue;
    final today = DateUtils.dateOnly(DateTime.now());
    final dueDay = due == null ? null : DateUtils.dateOnly(due);
    final overdue = !settled && dueDay != null && dueDay.isBefore(today);
    final dueSoon = !settled &&
        !overdue &&
        dueDay != null &&
        dueDay.difference(today).inDays <= 7;
    final amber = colors.isDark ? colors.gold : const Color(0xFFD97706);
    final personLabel = debt.isPayLater
        ? '${debt.person} · ${debt.paidInstallments} of ${debt.installments} paid'
        : '${debt.debtType == 'owed_by_me' ? 'To' : 'From'}: ${debt.person}';
    // Pay-later plans also say what the next installment costs.
    final nextPart = debt.isPayLater
        ? ' · ${AppMoneyFormat.currency(symbol, debt.nextInstallmentAmount)}'
        : '';
    // Every state carries an icon and a word, never colour alone.
    final (IconData dueIcon, Color dueTone, String dueText) = settled
        ? (Symbols.check_circle_rounded, colors.income, 'Paid off')
        : due == null
            ? (Symbols.event_busy_rounded, colors.textSecondary, 'No due date')
            : overdue
                ? (
                    Symbols.error_rounded,
                    colors.danger,
                    'Overdue since ${_shortDate(due)}$nextPart'
                  )
                : dueSoon
                    ? (
                        Symbols.schedule_rounded,
                        amber,
                        'Due soon · ${_shortDate(due)}$nextPart'
                      )
                    : (
                        Symbols.event_rounded,
                        colors.textSecondary,
                        '${debt.isPayLater ? 'Next' : 'Due'} ${_shortDate(due)}$nextPart'
                      );
    final dueLine = Row(
      children: [
        Icon(dueIcon, size: 16, color: dueTone),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            dueText,
            style: AppTypography.labelMedium.copyWith(
              fontSize: 12,
              fontWeight: overdue || dueSoon || settled
                  ? FontWeight.w600
                  : FontWeight.w500,
              // Amber fails contrast as small text, so "Due soon" keeps the
              // foreground ink; the icon is amber.
              color: overdue
                  ? colors.danger
                  : settled
                      ? colors.income
                      : dueSoon
                          ? colors.textPrimary
                          : colors.textSecondary,
            ),
          ),
        ),
      ],
    );
    final action = settled
        ? null
        : Semantics(
            // The visible words repeat on every row; the name tells them apart.
            label: '${debt.isPayLater ? 'Mark paid' : 'Record payment'}, '
                '${debt.name}',
            button: true,
            excludeSemantics: true,
            onTap: onPayment,
            child: PillButton(
              label: debt.isPayLater ? 'Mark paid' : 'Record payment',
              tone: colors.lavender,
              onPressed: onPayment,
            ),
          );
    // Large text: the action drops under the due line instead of squeezing it.
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 13;
    final small = AppTypography.bodySmall.copyWith(
        color: colors.textSecondary, fontFeatures: AppTypography.tabular);
    final provider = payLaterProvider(debt.person);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProgressRing(
            value: debt.progressPercent / 100,
            size: 52,
            trackColor: colors.isDark
                ? Colors.white.withValues(alpha: 0.14)
                : colors.border,
            semanticLabel: '${debt.progressPercent.round()}% paid',
            child: ExcludeSemantics(
              child: provider != null
                  ? CategoryIcon(
                      icon: getCategoryIcon(provider['icon'] as String),
                      color: Color(provider['color'] as int),
                      logoAsset: provider['logo'] as String?,
                      size: 28,
                    )
                  : Text(_initials,
                      textScaler: TextScaler.noScaling,
                      style: AppTypography.labelMedium.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: colors.lavender)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(debt.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.labelLarge.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary)),
                          const SizedBox(height: 2),
                          Text(personLabel,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: small),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              AppMoneyFormat.currency(
                                  symbol,
                                  settled
                                      ? debt.totalAmount
                                      : debt.remainingAmount),
                              style: AppTypography.moneyStyle(MoneySize.body)
                                  .copyWith(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textPrimary),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(settled ? 'paid' : 'left',
                              maxLines: 1, style: small),
                        ],
                      ),
                    ),
                    _menu(colors),
                  ],
                ),
                if (!settled && debt.paidAmount > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                      '${AppMoneyFormat.currency(symbol, debt.paidAmount)} of '
                      '${AppMoneyFormat.currency(symbol, debt.totalAmount)} paid',
                      style: small),
                ],
                if (debt.notes.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(debt.notes,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small),
                ],
                const SizedBox(height: 6),
                if (stacked) ...[
                  dueLine,
                  if (action != null) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(fit: BoxFit.scaleDown, child: action),
                    ),
                  ],
                ] else
                  Row(
                    children: [
                      Expanded(child: dueLine),
                      if (action != null) ...[
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 170),
                          child:
                              FittedBox(fit: BoxFit.scaleDown, child: action),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _menu(AppColors colors) => PopupMenuButton<String>(
        tooltip: 'More options for ${debt.name}',
        icon: Icon(Symbols.more_vert_rounded,
            size: 20, color: colors.textSecondary),
        onSelected: (v) {
          if (v == 'delete') onDelete();
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Symbols.delete_rounded, size: 20, color: colors.danger),
                const SizedBox(width: 10),
                Text('Delete', style: TextStyle(color: colors.danger)),
              ],
            ),
          ),
        ],
      );
}
