import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../models/savings_goal_model.dart';
import '../providers/profile_provider.dart';
import '../providers/savings_goal_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/attempt_write.dart';
import '../utils/top_toast.dart';
import '../widgets/app_animations.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/layout/moon_disc.dart';
import '../widgets/layout/open_list.dart';
import '../widgets/layout/section_header.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/money_text.dart';
import '../widgets/root_back_handler.dart';
import 'savings_goal_forms.dart';

class SavingsGoalsScreen extends StatefulWidget {
  const SavingsGoalsScreen({super.key});

  @override
  State<SavingsGoalsScreen> createState() => _SavingsGoalsScreenState();
}

class _SavingsGoalsScreenState extends State<SavingsGoalsScreen> {
  /// Goal shown in the hero. Defaults to the one nearest to done.
  String? _featuredId;

  /// Milestone chip. Gold is reserved for these three moments.
  (String, IconData)? _milestone(SavingsGoalModel g) {
    final pct = g.progressPercent;
    if (pct >= 100) return ('Complete', Symbols.check_circle_rounded);
    if (pct >= 75) return ('Almost there', Symbols.auto_awesome_rounded);
    if (pct >= 50) return ('Past halfway', Symbols.auto_awesome_rounded);
    return null;
  }

  String _money(String symbol, double v) =>
      AppMoneyFormat.currency(symbol, v, decimalDigits: 0);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SavingsGoalProvider>();
    final auth = context.watch<ProfileProvider>();
    final symbol = auth.currencySymbol;
    final goals = provider.goals;
    final saved = goals.fold<double>(0, (s, g) => s + g.savedAmount);

    final sorted = List<SavingsGoalModel>.from(goals)
      ..sort((a, b) => b.progressPercent.compareTo(a.progressPercent));
    final featured = sorted.isEmpty
        ? null
        : sorted.firstWhere((g) => g.id == _featuredId,
            orElse: () => sorted.first);
    final rest = sorted.where((g) => g.id != featured?.id).toList();

    final Widget body;
    if (provider.isLoading && goals.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (provider.error != null && goals.isEmpty) {
      body = Center(
        child: ErrorState(
          message: provider.error!,
          onRetry: () => provider.fetchGoals(auth.userId),
        ),
      );
    } else if (goals.isEmpty) {
      body = Center(
        child: ListView(
          shrinkWrap: true,
          children: [
            EmptyState(
              icon: Symbols.savings_rounded,
              title: 'No savings goals yet',
              subtitle: 'Set a target and watch\nthe ring close.',
              actionLabel: 'Create a goal',
              onAction: () => _showAddSheet(context, auth.userId),
            )
          ],
        ),
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.gutter, 4, AppSpacing.gutter, AppSpacing.huge),
        children: staggered([
          if (featured != null) _featured(context, featured, symbol),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: 28),
            const SectionHeader(label: 'Other goals'),
            const SizedBox(height: 4),
            OpenList(
              indent: 58,
              children: [for (final g in rest) _goalRow(context, g, symbol)],
            ),
          ],
        ]),
      );
    }

    return RootBackHandler(
      child: AppScaffold(
        padHorizontal: false,
        aurora: AuroraPageHeader(
          title: 'Savings goals',
          subtitle: 'Plan and achieve your goals',
          figure: goals.isEmpty ? null : _money(symbol, saved),
          figureCaption: 'saved so far',
          actions: [
            CircleIconButton(
              icon: Symbols.add_rounded,
              label: 'Add savings goal',
              glass: true,
              onTap: () => _showAddSheet(context, auth.userId),
            ),
          ],
        ),
        body: body,
      ),
    );
  }

  /// The featured goal: a moon filling with its savings, lit from the right
  /// as the real one waxes, then its facts and Add money.
  Widget _featured(BuildContext context, SavingsGoalModel goal, String symbol) {
    final colors = context.colors;
    final milestone = _milestone(goal);
    // Amber reads on white where the Midnight gold would wash out.
    final amber = colors.isDark ? colors.gold : const Color(0xFFD97706);
    final body = AppTypography.bodyMedium.copyWith(
        color: colors.textSecondary, fontFeatures: AppTypography.tabular);
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            Center(
              child: MoonDisc(
                  // Another goal's moon starts fresh rather than morphing.
                  key: ValueKey(goal.id),
                  lit: goal.progressPercent / 100,
                  size: 184,
                  waxing: true,
                  onPage: true,
                  glow: true),
            ),
            const SizedBox(height: 18),
            _name(context, goal,
                AppTypography.titleLarge.copyWith(color: colors.textPrimary),
                center: true),
            const SizedBox(height: 4),
            Text('${goal.progressPercent.round()}% there',
                textAlign: TextAlign.center,
                style: AppTypography.labelLarge.copyWith(
                    fontWeight: FontWeight.w600, color: colors.lavender)),
            const SizedBox(height: 6),
            Text(
                '${_money(symbol, goal.savedAmount)} of '
                '${_money(symbol, goal.targetAmount)}',
                textAlign: TextAlign.center,
                style: body.copyWith(color: colors.textPrimary)),
            const SizedBox(height: 2),
            Text(
                goal.deadline == null
                    ? 'No deadline'
                    : 'Due ${DateFormat('d MMM yyyy').format(goal.deadline!)}',
                textAlign: TextAlign.center,
                style: body),
            if (milestone != null) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(milestone.$2, size: 15, color: amber),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(milestone.$1,
                        style: AppTypography.bodySmall.copyWith(
                            fontWeight: FontWeight.w600, color: amber)),
                  ),
                ],
              ),
            ],
            if (!goal.isCompleted) ...[
              const SizedBox(height: 16),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: AppButton(
                    label: 'Add money',
                    icon: Symbols.add_rounded,
                    onPressed: () =>
                        _showContributeSheet(context, goal, symbol),
                  ),
                ),
              ),
            ],
          ],
        ),
        Positioned(right: 0, top: 0, child: _menu(context, goal)),
      ],
    );
  }

  /// The goal's own icon and its name.
  Widget _name(BuildContext context, SavingsGoalModel goal, TextStyle style,
      {bool center = false}) {
    final size = center ? 24.0 : 18.0;
    final icon = getCategoryIcon(goal.icon);
    return Row(
      mainAxisAlignment:
          center ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        categoryArt(context, icon, size) ??
            Icon(icon,
                size: size,
                color: context.colors.categoryTone(Color(goal.color))),
        SizedBox(width: center ? 8 : 6),
        Flexible(
          child: Text(goal.name,
              maxLines: center ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: style),
        ),
      ],
    );
  }

  /// Another goal: its own small moon, name, saved of target and share.
  /// Tapping features it above.
  Widget _goalRow(BuildContext context, SavingsGoalModel goal, String symbol) {
    final colors = context.colors;
    return InkWell(
      onTap: () => setState(() => _featuredId = goal.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            MoonDisc(
                lit: goal.progressPercent / 100,
                size: 44,
                waxing: true,
                onPage: true),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _name(
                      context,
                      goal,
                      AppTypography.labelLarge.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary)),
                  const SizedBox(height: 3),
                  Text(
                    '${_money(symbol, goal.savedAmount)} of '
                    '${_money(symbol, goal.targetAmount)}',
                    style: AppTypography.bodySmall.copyWith(
                        color: colors.textSecondary,
                        fontFeatures: AppTypography.tabular),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${goal.progressPercent.round()}%',
                    style: AppTypography.moneyStyle(MoneySize.body).copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary)),
                if (goal.deadline case final deadline?) ...[
                  const SizedBox(height: 3),
                  Text(DateFormat('MMM yyyy').format(deadline),
                      style: AppTypography.bodySmall
                          .copyWith(color: colors.textSecondary)),
                ],
              ],
            ),
            _menu(context, goal),
          ],
        ),
      ),
    );
  }

  Widget _menu(BuildContext context, SavingsGoalModel goal) {
    final colors = context.colors;
    return PopupMenuButton<String>(
      tooltip: 'More options for ${goal.name}',
      icon: Icon(Symbols.more_vert_rounded,
          size: 20, color: colors.textSecondary),
      onSelected: (v) async {
        if (v != 'delete') return;
        final provider = context.read<SavingsGoalProvider>();
        final ok = await showConfirmDialog(
          context,
          title: 'Delete "${goal.name}"?',
          message: 'This action cannot be undone.',
          confirmLabel: 'Delete',
          destructive: true,
        );
        if (!ok || !context.mounted) return;
        final deleted = await attemptWrite(
          context,
          () => provider.deleteGoal(goal.id),
          failure: "Couldn't delete ${goal.name}",
        );
        if (deleted && context.mounted) {
          showTopToast(context, '${goal.name} deleted');
        }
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

  void _showAddSheet(BuildContext context, String userId) {
    showAppBottomSheet<void>(
      context,
      title: 'New savings goal',
      child: AddGoalForm(userId: userId),
    );
  }

  void _showContributeSheet(
      BuildContext context, SavingsGoalModel goal, String symbol) {
    showAppBottomSheet<void>(
      context,
      title: 'Add to ${goal.name}',
      subtitle:
          '${AppMoneyFormat.currency(symbol, goal.savedAmount)} of ${AppMoneyFormat.currency(symbol, goal.targetAmount)} saved \u00b7 ${goal.progressPercent.round()}%',
      child: ContributeForm(goal: goal, symbol: symbol),
    );
  }
}
