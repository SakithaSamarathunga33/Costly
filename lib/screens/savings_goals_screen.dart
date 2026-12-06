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
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/layout/section_header.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/money_text.dart';
import '../widgets/progress/app_progress_bar.dart';
import '../widgets/progress/progress_ring.dart';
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
    final colors = context.colors;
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
          if (featured != null) _featuredCard(context, featured, symbol),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: 24),
            const SectionHeader(label: 'Other goals'),
            const SizedBox(height: 8),
            AppCard(
              padding: EdgeInsets.zero,
              // The rows' ink paints on this clipped Material, so a tap on
              // the first or last row keeps the card's rounded corners.
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      for (final (i, g) in rest.indexed) ...[
                        if (i > 0)
                          Divider(
                              height: 1,
                              thickness: 1,
                              indent: 16,
                              endIndent: 16,
                              color: colors.border),
                        _goalRow(context, g, symbol),
                      ],
                    ],
                  ),
                ),
              ),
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
          figureCaption: 'saved',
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

  /// The featured goal, as on the board: name and its three facts beside the
  /// ring, the milestone chip, then Add money.
  Widget _featuredCard(
      BuildContext context, SavingsGoalModel goal, String symbol) {
    final colors = context.colors;
    final milestone = _milestone(goal);
    // Amber reads on white where the Midnight gold would wash out.
    final amber = colors.isDark ? colors.gold : const Color(0xFFD97706);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(goal.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.titleMedium
                                  .copyWith(color: colors.textPrimary)),
                        ),
                        _menu(context, goal),
                      ],
                    ),
                    _fact(context, Symbols.track_changes_rounded, 'Target',
                        _money(symbol, goal.targetAmount)),
                    const SizedBox(height: 6),
                    _fact(context, Symbols.savings_rounded, 'Saved',
                        _money(symbol, goal.savedAmount)),
                    const SizedBox(height: 6),
                    goal.deadline == null
                        ? _fact(context, Symbols.calendar_today_rounded, 'Due',
                            'No deadline')
                        : _fact(context, Symbols.calendar_today_rounded, 'Due',
                            DateFormat('d MMM yyyy').format(goal.deadline!)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ProgressRing(
                value: goal.progressPercent / 100,
                size: 104,
                particles: goal.progressPercent >= 50,
                semanticLabel: '${goal.progressPercent.round()}% saved',
                // Large text scales would spill past the stroke; shrink instead.
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('${goal.progressPercent.round()}%',
                        style: AppTypography.moneyStyle(MoneySize.headline)
                            .copyWith(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary)),
                  ),
                ),
              ),
            ],
          ),
          if (milestone != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: amber.withValues(alpha: colors.isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(milestone.$2, size: 13, color: amber),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(milestone.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: amber)),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (!goal.isCompleted) ...[
            const SizedBox(height: 16),
            AppButton(
              label: 'Add money',
              icon: Symbols.add_rounded,
              onPressed: () => _showContributeSheet(context, goal, symbol),
            ),
          ],
        ],
      ),
    );
  }

  /// "Target: Rs 300,000" with a small leading icon; wraps at large text.
  Widget _fact(
      BuildContext context, IconData icon, String label, String value) {
    final colors = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 15, color: colors.textSecondary),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$label: '),
              TextSpan(
                  text: value,
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                      fontFeatures: AppTypography.tabular)),
            ]),
            style:
                AppTypography.bodySmall.copyWith(color: colors.textSecondary),
          ),
        ),
      ],
    );
  }

  /// 44px tile tinted with the goal's own colour.
  Widget _iconTile(BuildContext context, SavingsGoalModel goal) {
    final colors = context.colors;
    final tone = colors.categoryTone(Color(goal.color));
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: colors.isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Center(
          child: categoryArt(context, getCategoryIcon(goal.icon), 26) ??
              Icon(getCategoryIcon(goal.icon), size: 22, color: tone)),
    );
  }

  /// One row in the other-goals card: tile, name and share, saved over the
  /// target, then the bar. Tapping promotes the goal to the featured card.
  Widget _goalRow(BuildContext context, SavingsGoalModel goal, String symbol) {
    final colors = context.colors;
    return InkWell(
      onTap: () => setState(() => _featuredId = goal.id),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 14),
        child: Row(
          children: [
            _iconTile(context, goal),
            const SizedBox(width: 12),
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
                            Text(goal.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelLarge.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary)),
                            const SizedBox(height: 2),
                            Text(
                              goal.deadline == null
                                  ? '${goal.progressPercent.round()}% · No deadline'
                                  : '${goal.progressPercent.round()}% · Target ${DateFormat('MMM yyyy').format(goal.deadline!)}',
                              style: AppTypography.bodySmall.copyWith(
                                  color: colors.textSecondary,
                                  fontFeatures: AppTypography.tabular),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Capped, so a big figure at 2x text shrinks instead
                      // of squeezing the name.
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('${_money(symbol, goal.savedAmount)} /',
                                  style:
                                      AppTypography.moneyStyle(MoneySize.body)
                                          .copyWith(
                                              fontSize: 13,
                                              color: colors.textPrimary)),
                              Text(_money(symbol, goal.targetAmount),
                                  style:
                                      AppTypography.moneyStyle(MoneySize.body)
                                          .copyWith(
                                              fontSize: 13,
                                              color: colors.textSecondary)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AppProgressBar(
                      value: goal.progressPercent / 100,
                      color: colors.primary,
                      height: 6),
                ],
              ),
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
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: colors.border)),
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
