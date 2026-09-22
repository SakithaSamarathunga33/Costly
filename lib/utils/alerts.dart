import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../models/debt_model.dart';
import '../models/recurring_transaction_model.dart';
import '../models/savings_goal_model.dart';

/// Colour family for an alert row; the sheet maps these onto theme colours.
enum AlertTone { danger, warning, info, success }

class AppAlert {
  const AppAlert({
    required this.icon,
    required this.tone,
    required this.title,
    required this.message,
    required this.route,
  });

  final IconData icon;
  final AlertTone tone;
  final String title;
  final String message;

  /// Where tapping the row goes.
  final String route;
}

/// Everything worth telling the user about right now, derived from data the
/// providers already hold — nothing is stored, so the list is always current.
///
/// Ordered most urgent first: money already overspent, then things due, then
/// good news.
List<AppAlert> buildAlerts({
  required double budgetOverall,
  required double spentThisMonth,
  required List<RecurringTransactionModel> recurring,
  required List<DebtModel> debts,
  required List<SavingsGoalModel> goals,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final alerts = <AppAlert>[];

  if (budgetOverall > 0) {
    final used = spentThisMonth / budgetOverall * 100;
    if (used >= 100) {
      alerts.add(AppAlert(
        icon: Symbols.error_rounded,
        tone: AlertTone.danger,
        title: 'Budget exceeded',
        message:
            'You have spent ${used.round()}% of this month\'s budget.',
        route: '/budget_settings',
      ));
    } else if (used >= 80) {
      alerts.add(AppAlert(
        icon: Symbols.warning_rounded,
        tone: AlertTone.warning,
        title: 'Budget almost gone',
        message: '${used.round()}% of this month\'s budget is used.',
        route: '/budget_settings',
      ));
    }
  }

  for (final debt in debts) {
    if (debt.isSettled || debt.dueDate == null) continue;
    final due = DateTime(
        debt.dueDate!.year, debt.dueDate!.month, debt.dueDate!.day);
    final days = due.difference(today).inDays;
    if (days > 7) continue;
    final owedByMe = debt.debtType == 'owed_by_me';
    alerts.add(AppAlert(
      icon: Symbols.handshake_rounded,
      tone: days < 0 ? AlertTone.danger : AlertTone.warning,
      title: days < 0
          ? '${owedByMe ? 'Payment' : 'Repayment'} overdue'
          : '${owedByMe ? 'Payment' : 'Repayment'} due ${_when(days)}',
      message: '${debt.name} · ${debt.person}',
      route: '/debts',
    ));
  }

  for (final r in recurring) {
    if (!r.isActive) continue;
    final due = DateTime(
        r.nextDueDate.year, r.nextDueDate.month, r.nextDueDate.day);
    final days = due.difference(today).inDays;
    if (days < 0 || days > 3) continue;
    alerts.add(AppAlert(
      icon: Symbols.autorenew_rounded,
      tone: AlertTone.info,
      title: '${r.title} ${_when(days)}',
      message: 'Recurring ${r.type} · ${r.frequency}',
      route: '/recurring_transactions',
    ));
  }

  for (final goal in goals) {
    if (goal.isCompleted) {
      alerts.add(AppAlert(
        icon: Symbols.celebration_rounded,
        tone: AlertTone.success,
        title: 'Goal reached',
        message: '${goal.name} is fully funded.',
        route: '/savings_goals',
      ));
      continue;
    }
    final deadline = goal.deadline;
    if (deadline == null) continue;
    final days =
        DateTime(deadline.year, deadline.month, deadline.day)
            .difference(today)
            .inDays;
    if (days < 0) {
      alerts.add(AppAlert(
        icon: Symbols.savings_rounded,
        tone: AlertTone.warning,
        title: 'Goal deadline passed',
        message:
            '${goal.name} is at ${goal.progressPercent.round()}% of target.',
        route: '/savings_goals',
      ));
    } else if (days <= 7) {
      alerts.add(AppAlert(
        icon: Symbols.savings_rounded,
        tone: AlertTone.info,
        title: 'Goal deadline ${_when(days)}',
        message:
            '${goal.name} is at ${goal.progressPercent.round()}% of target.',
        route: '/savings_goals',
      ));
    }
  }

  return alerts;
}

String _when(int days) => switch (days) {
      < 0 => 'overdue',
      0 => 'today',
      1 => 'tomorrow',
      _ => 'in $days days',
    };
