import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/profile_provider.dart';
import '../providers/debt_provider.dart';
import '../models/debt_model.dart';
import 'debt_forms.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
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
import '../widgets/money/category_icon.dart';
import '../widgets/money/money_text.dart';
import '../widgets/progress/app_progress_bar.dart';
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

    return AppScaffold(
      aurora: AuroraPageHeader(
        title: 'Debts & loans',
        // What the user still has to pay. Owed and owing are opposite
        // directions, so they are never summed; the card below shows both.
        // No figure until the debts are in: "0" would read as a real total.
        figure: provider.isLoading && provider.debts.isEmpty
            ? null
            : AppMoneyFormat.currency(symbol, provider.totalOwedByMe,
                decimalDigits: 0),
        figureCaption: 'to pay',
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          provider.isLoading && provider.debts.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.only(top: 6, bottom: 110),
                  children: [
                    _DebtSummary(
                      owe: provider.totalOwedByMe,
                      owed: provider.totalOwedToMe,
                      symbol: symbol,
                    ),
                    const SizedBox(height: 16),
                    SegmentedToggle<String>(
                      options: const [
                        SegmentOption('owed_by_me', 'Owed by me'),
                        SegmentOption('owed_to_me', 'Owed to me'),
                        SegmentOption('paylater', 'Pay later'),
                      ],
                      value: _tab,
                      filled: true,
                      onChanged: (v) => setState(() => _tab = v),
                    ),
                    const SizedBox(height: 18),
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
                      _GroupCard(children: [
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

/// "I owe" and "Owed to me" side by side in one card. Each figure is named
/// by its word, so it reads without colour.
class _DebtSummary extends StatelessWidget {
  const _DebtSummary(
      {required this.owe, required this.owed, required this.symbol});

  final double owe;
  final double owed;
  final String symbol;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    // The word carries the direction; the money ink only repeats it.
    Widget figure(String label, double amount, Color tone) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodySmall
                    .copyWith(color: colors.textSecondary)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                AppMoneyFormat.currency(symbol, amount, decimalDigits: 0),
                style: AppTypography.moneyStyle(MoneySize.headline)
                    .copyWith(fontSize: 20, color: tone),
              ),
            ),
          ],
        );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      child: Semantics(
        container: true,
        label: 'I owe ${MoneyText.spoken(MoneyType.neutral, owe, symbol)}, '
            'owed to me ${MoneyText.spoken(MoneyType.neutral, owed, symbol)}',
        excludeSemantics: true,
        child: IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: figure('I owe', owe, colors.expense),
              ),
              VerticalDivider(width: 28, thickness: 1, color: colors.border),
              Expanded(
                child: figure('Owed to me', owed, colors.income),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Short due date: the year only when it is not this one.
String _shortDate(DateTime d) =>
    DateFormat(d.year == DateTime.now().year ? 'd MMM' : 'd MMM yyyy')
        .format(d);

/// Rows in one card with hairline dividers (the Aurora list look).
class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      clipBehavior: Clip.antiAlias,
      // Ink of the rows' buttons paints here, above the card's fill.
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            for (final (i, row) in children.indexed) ...[
              if (i > 0)
                Divider(
                    height: 1,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                    color: colors.border),
              row,
            ],
          ],
        ),
      ),
    );
  }
}

/// One debt or pay-later plan as a row of the group card.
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
    final numStyle = AppTypography.labelMedium.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: colors.textPrimary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final mutedSpan =
        TextStyle(color: colors.textSecondary, fontWeight: FontWeight.w500);
    final dueLine = Row(
      children: [
        Icon(dueIcon, size: 18, color: dueTone),
        const SizedBox(width: 8),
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
              label: debt.isPayLater ? 'Mark paid' : 'Record Payment',
              icon:
                  debt.isPayLater ? Symbols.check_rounded : Symbols.add_rounded,
              tone: colors.lavender,
              onPressed: onPayment,
            ),
          );
    // Large text: the action drops under the due line instead of squeezing it.
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 13;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 6, 14),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (payLaterProvider(debt.person) case final p?)
                  CategoryIcon(
                    icon: getCategoryIcon(p['icon'] as String),
                    color: Color(p['color'] as int),
                    logoAsset: p['logo'] as String?,
                    size: 44,
                  )
                else
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.lavender
                          .withValues(alpha: colors.isDark ? 0.16 : 0.10),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(_initials,
                        style: AppTypography.labelMedium.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: colors.lavender)),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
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
                          style: AppTypography.bodySmall
                              .copyWith(color: colors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 2,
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
                          style: AppTypography.moneyStyle(MoneySize.title)
                              .copyWith(color: colors.textPrimary),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(settled ? 'paid' : 'left',
                          maxLines: 1,
                          style: AppTypography.bodySmall
                              .copyWith(color: colors.textSecondary)),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More options for ${debt.name}',
                  icon: Icon(Symbols.more_vert_rounded,
                      size: 20, color: colors.textSecondary),
                  color: colors.surface,
                  surfaceTintColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      side: BorderSide(color: colors.border)),
                  onSelected: (v) {
                    if (v == 'delete') onDelete();
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Symbols.delete_rounded,
                              size: 20, color: colors.danger),
                          const SizedBox(width: 10),
                          Text('Delete',
                              style: TextStyle(color: colors.danger)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Padding(
              // The card's right padding is slim for the menu button's own.
              padding: const EdgeInsets.only(right: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: numStyle,
                            children: [
                              TextSpan(text: 'Paid ', style: mutedSpan),
                              TextSpan(
                                  text: AppMoneyFormat.currency(
                                      symbol, debt.paidAmount)),
                              TextSpan(
                                text:
                                    ' of ${AppMoneyFormat.currency(symbol, debt.totalAmount)}',
                                style: mutedSpan,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('${debt.progressPercent.round()}%',
                          style: numStyle.copyWith(color: colors.lavender)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AppProgressBar(
                    value: debt.progressPercent / 100,
                    color: settled ? colors.income : colors.primary,
                  ),
                  if (debt.notes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(debt.notes,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall
                            .copyWith(color: colors.textSecondary)),
                  ],
                  Divider(height: 24, thickness: 1, color: colors.border),
                  if (stacked) ...[
                    dueLine,
                    if (action != null) ...[
                      const SizedBox(height: 10),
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
                          action,
                        ],
                      ],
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
