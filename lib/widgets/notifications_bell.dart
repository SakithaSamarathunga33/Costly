import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../providers/budget_provider.dart';
import '../providers/debt_provider.dart';
import '../providers/recurring_transaction_provider.dart';
import '../providers/savings_goal_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/alerts.dart';
import 'feedback/empty_state.dart';
import 'layout/app_bottom_sheet.dart';

/// Header bell: opens the alert list, with a dot when something needs
/// attention. Notification *settings* live in the side drawer, not here.
class NotificationsBell extends StatelessWidget {
  const NotificationsBell({super.key});

  static List<AppAlert> _alerts(BuildContext context) => buildAlerts(
        budgetOverall: context.read<BudgetProvider>().budget?.overall ?? 0,
        spentThisMonth: context.read<TransactionProvider>().totalExpenses,
        recurring: context.read<RecurringTransactionProvider>().items,
        debts: context.read<DebtProvider>().debts,
        goals: context.read<SavingsGoalProvider>().goals,
        now: DateTime.now(),
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // watch, not read: the badge has to follow provider updates.
    context.watch<BudgetProvider>();
    context.watch<TransactionProvider>();
    context.watch<DebtProvider>();
    context.watch<RecurringTransactionProvider>();
    context.watch<SavingsGoalProvider>();
    final count = _alerts(context).length;

    return Semantics(
      button: true,
      label: count == 0 ? 'Notifications' : 'Notifications, $count new',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _showSheet(context),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.surface,
                    border: Border.all(color: colors.border),
                    boxShadow: AppShadows.card(Theme.of(context).brightness),
                  ),
                  child: Icon(Symbols.notifications_rounded,
                      size: 22, color: colors.textSecondary),
                ),
                if (count > 0)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 18),
                      height: 18,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: colors.danger,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        border: Border.all(color: colors.background, width: 2),
                      ),
                      child: Center(
                        child: Text(
                          count > 9 ? '9+' : '$count',
                          style: AppTypography.labelSmall.copyWith(
                              fontSize: 10,
                              height: 1,
                              fontWeight: FontWeight.w700,
                              color: Colors.white),
                        ),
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

  void _showSheet(BuildContext context) {
    final alerts = _alerts(context);
    showAppBottomSheet<void>(
      context,
      title: 'Notifications',
      subtitle: alerts.isEmpty
          ? 'Nothing needs your attention'
          : '${alerts.length} item${alerts.length == 1 ? '' : 's'} need attention',
      child: alerts.isEmpty
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
              child: EmptyState(
                icon: Symbols.notifications_off_rounded,
                title: 'All clear',
                subtitle: 'Budget alerts, due payments and goal deadlines show up here.',
              ),
            )
          : ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl, AppSpacing.sm, AppSpacing.xl, AppSpacing.xl),
              itemCount: alerts.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (ctx, i) => _AlertRow(alert: alerts[i]),
            ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.alert});

  final AppAlert alert;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (ink, tint) = switch (alert.tone) {
      AlertTone.danger => (colors.danger, colors.dangerTint),
      AlertTone.warning => (colors.warningInk, colors.warningTint),
      AlertTone.info => (colors.info, colors.info.withValues(alpha: 0.14)),
      AlertTone.success => (colors.income, colors.incomeTint),
    };

    return Material(
      color: colors.surfaceVariant,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () {
          Navigator.pop(context);
          Navigator.pushNamed(context, alert.route);
        },
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(alert.icon, size: 21, color: ink),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.title,
                      style: AppTypography.bodyLarge.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      alert.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                          fontSize: 12, color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(Symbols.chevron_right_rounded,
                  size: 20, color: colors.textDisabled),
            ],
          ),
        ),
      ),
    );
  }
}
