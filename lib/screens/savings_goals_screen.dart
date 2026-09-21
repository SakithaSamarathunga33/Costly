import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/auth_provider.dart';
import '../providers/savings_goal_provider.dart';
import '../models/savings_goal_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/money_text.dart';
import '../widgets/progress/app_progress_bar.dart';

class SavingsGoalsScreen extends StatelessWidget {
  const SavingsGoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final provider = context.watch<SavingsGoalProvider>();
    final auth = context.watch<AuthProvider>();
    final symbol = auth.currencySymbol;
    final goals = provider.goals;
    final saved = goals.fold<double>(0, (s, g) => s + g.savedAmount);
    final target = goals.fold<double>(0, (s, g) => s + g.targetAmount);
    final done = goals.where((g) => g.isCompleted).length;
    final pct = target > 0 ? (saved / target).clamp(0.0, 1.0) : 0.0;

    return AppScaffold(
      topBar: const AppTopBar.standard(title: 'Savings Goals'),
      body: Stack(
        fit: StackFit.expand,
        children: [
          provider.isLoading && goals.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : goals.isEmpty
                  ? Center(
                      child: EmptyState(
                        icon: Icons.savings_rounded,
                        title: 'No savings goals yet',
                        subtitle: 'Create a goal and track your progress',
                        actionLabel: 'New goal',
                        onAction: () => _showAddSheet(context, auth.userId),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.only(top: 6, bottom: 110),
                      children: [
                        _hero(context, saved, target, pct, done, goals.length, symbol),
                        const SizedBox(height: 16),
                        for (final goal in goals)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: _GoalCard(
                              goal: goal,
                              symbol: symbol,
                              onContribute: () => _showContributeSheet(context, goal, symbol),
                              onDelete: () async {
                                final ok = await showConfirmDialog(
                                  context,
                                  title: 'Delete "${goal.name}"?',
                                  message: "This can't be undone.",
                                  confirmLabel: 'Delete',
                                  destructive: true,
                                );
                                if (!ok || !context.mounted) return;
                                await provider.deleteGoal(goal.id);
                                if (context.mounted) showTopToast(context, '${goal.name} deleted');
                              },
                            ),
                          ),
                      ],
                    ),
          Positioned(
            right: 0,
            bottom: 24,
            child: GestureDetector(
              onTap: () => _showAddSheet(context, auth.userId),
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: colors.gradient,
                  boxShadow: AppShadows.floating(Theme.of(context).brightness),
                ),
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context, double saved, double target, double pct, int done, int count, String symbol) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: colors.gradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: AppShadows.floating(Theme.of(context).brightness),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            height: 92,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: CircularProgressIndicator(
                    value: pct,
                    strokeWidth: 11,
                    color: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                Text('${(pct * 100).round()}%',
                    style: AppTypography.titleLarge.copyWith(fontSize: 19, color: Colors.white)),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('TOTAL SAVED',
                    style: AppTypography.labelSmall.copyWith(color: Colors.white.withValues(alpha: 0.82))),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    AppMoneyFormat.currency(symbol, saved),
                    style: AppTypography.headlineMoney.copyWith(fontSize: 26, letterSpacing: -0.7, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'of ${AppMoneyFormat.currency(symbol, target)} · $done of $count completed',
                  style: AppTypography.labelMedium.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showAddSheet(BuildContext context, String userId) {
    showAppBottomSheet<void>(
      context,
      title: 'New Savings Goal',
      child: _AddGoalForm(userId: userId),
    );
  }

  void _showContributeSheet(BuildContext context, SavingsGoalModel goal, String symbol) {
    showAppBottomSheet<void>(
      context,
      title: 'Add to ${goal.name}',
      subtitle:
          '${AppMoneyFormat.currency(symbol, goal.savedAmount)} of ${AppMoneyFormat.currency(symbol, goal.targetAmount)} saved · ${goal.progressPercent.round()}%',
      child: _ContributeForm(goal: goal, symbol: symbol),
    );
  }
}

class _GoalCard extends StatelessWidget {
  final SavingsGoalModel goal;
  final String symbol;
  final VoidCallback onContribute;
  final VoidCallback onDelete;

  const _GoalCard({
    required this.goal,
    required this.symbol,
    required this.onContribute,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final goalColor = Color(goal.color);
    final done = goal.isCompleted;
    final deadline = goal.deadline;
    String due;
    if (done) {
      due = 'Goal reached · nice work';
    } else if (deadline != null) {
      final left = DateUtils.dateOnly(deadline).difference(DateUtils.dateOnly(DateTime.now())).inDays;
      due = 'By ${DateFormat('d MMM yyyy').format(deadline)} · ${left < 0 ? 'overdue' : '$left days left'}';
    } else {
      due = 'No deadline';
    }
    return AppCard(
      padding: const EdgeInsets.all(17),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: goalColor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                child: Icon(getCategoryIcon(goal.icon), color: goalColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(goal.name, style: AppTypography.labelLarge.copyWith(color: colors.textPrimary)),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        style: AppTypography.labelMedium.copyWith(
                          fontWeight: FontWeight.w500,
                          color: colors.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        children: [
                          TextSpan(text: AppMoneyFormat.currency(symbol, goal.savedAmount)),
                          TextSpan(
                            text: ' of ${AppMoneyFormat.currency(symbol, goal.targetAmount)}',
                            style: TextStyle(color: colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (done)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: colors.incomeTint, borderRadius: BorderRadius.circular(999)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle_rounded, size: 15, color: colors.income),
                      const SizedBox(width: 5),
                      Text('Done!',
                          style: AppTypography.labelSmall
                              .copyWith(letterSpacing: 0, color: colors.income)),
                    ],
                  ),
                ),
              PopupMenuButton<String>(
                tooltip: 'More',
                icon: Icon(Icons.more_vert_rounded, size: 21, color: colors.textDisabled),
                color: colors.surface,
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                onSelected: (v) {
                  if (v == 'delete') onDelete();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_rounded, size: 20, color: colors.danger),
                        const SizedBox(width: 10),
                        Text('Delete', style: TextStyle(color: colors.danger, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 13),
          AppProgressBar(value: goal.progressPercent / 100, color: goalColor, height: 8),
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: Text(
                  due,
                  style: AppTypography.labelMedium.copyWith(fontSize: 12, color: done ? colors.income : colors.textSecondary),
                ),
              ),
              if (!done) PillButton(label: '+ Add', onPressed: onContribute),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddGoalForm extends StatefulWidget {
  final String userId;
  const _AddGoalForm({required this.userId});

  @override
  State<_AddGoalForm> createState() => _AddGoalFormState();
}

class _AddGoalFormState extends State<_AddGoalForm> {
  final _nameCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  String _icon = 'savings';
  int _color = 0xFF5D3891;
  DateTime? _deadline;
  bool _saving = false;

  static const _icons = [
    'savings', 'flight', 'home', 'laptop', 'directions_car',
    'fitness_center', 'school', 'card_giftcard', 'favorite',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final target = double.tryParse(_targetCtrl.text.trim()) ?? 0;
    if (name.isEmpty || target <= 0) {
      showTopToast(context, 'Enter a valid name and target', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<SavingsGoalProvider>().addGoal(
            userId: widget.userId,
            name: name,
            targetAmount: target,
            icon: _icon,
            color: _color,
            deadline: _deadline,
          );
      if (!mounted) return;
      Navigator.pop(context);
      showTopToast(context, 'Goal created!');
    } catch (e) {
      if (!mounted) return;
      showTopToast(context, 'Failed to save goal', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Text(t, style: AppTypography.labelMedium.copyWith(color: colors.textSecondary)),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(label: 'Goal name', controller: _nameCtrl, hint: 'e.g. Vacation'),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Target amount',
          controller: _targetCtrl,
          hint: '0',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 16),
        label('Icon'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final ic in _icons)
              GestureDetector(
                onTap: () => setState(() => _icon = ic),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _icon == ic ? colors.primary : colors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(getCategoryIcon(ic), color: _icon == ic ? Colors.white : colors.primary, size: 22),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        label('Color'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final c in kColorPool)
              GestureDetector(
                onTap: () => setState(() => _color = c),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Color(c),
                    shape: BoxShape.circle,
                    border: _color == c ? Border.all(color: colors.textPrimary, width: 2.5) : null,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        label('Deadline'),
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime.now().add(const Duration(days: 30)),
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
            );
            if (picked != null) setState(() => _deadline = picked);
          },
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today_rounded, size: 18, color: colors.textSecondary),
                const SizedBox(width: 8),
                Text(
                  _deadline == null ? 'Optional' : DateFormat('d MMM yyyy').format(_deadline!),
                  style: AppTypography.bodyLarge.copyWith(
                    fontSize: 14,
                    color: _deadline == null ? colors.textSecondary : colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(label: 'Create Goal', loading: _saving, onPressed: _saving ? null : _save),
      ],
    );
  }
}

class _ContributeForm extends StatefulWidget {
  final SavingsGoalModel goal;
  final String symbol;
  const _ContributeForm({required this.goal, required this.symbol});

  @override
  State<_ContributeForm> createState() => _ContributeFormState();
}

class _ContributeFormState extends State<_ContributeForm> {
  final _amountCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  double get _amount => double.tryParse(_amountCtrl.text.trim()) ?? 0;

  void _add(double v) => setState(() {
        final next = _amount + v;
        _amountCtrl.text = next == next.roundToDouble() ? next.toStringAsFixed(0) : next.toString();
      });

  Future<void> _save() async {
    final amount = _amount;
    if (amount <= 0) {
      showTopToast(context, 'Enter a valid amount', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final reached = widget.goal.savedAmount + amount >= widget.goal.targetAmount;
      await context.read<SavingsGoalProvider>().contribute(widget.goal.id, amount);
      if (!mounted) return;
      Navigator.pop(context);
      showTopToast(
        context,
        reached
            ? '${widget.goal.name} is fully funded'
            : '${AppMoneyFormat.currency(widget.symbol, amount)} added to ${widget.goal.name}',
      );
    } catch (e) {
      if (!mounted) return;
      showTopToast(context, 'Failed to update', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final numStyle = AppTypography.headlineMoney.copyWith(
      fontSize: 34,
      letterSpacing: -1,
      color: colors.textPrimary,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Column(
      children: [
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(color: colors.surfaceVariant, borderRadius: BorderRadius.circular(20)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(widget.symbol, style: AppTypography.labelLarge.copyWith(fontSize: 18, color: colors.textSecondary)),
              const SizedBox(width: 5),
              IntrinsicWidth(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 60),
                  child: TextField(
                    controller: _amountCtrl,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    textAlign: TextAlign.center,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    style: numStyle,
                    decoration: InputDecoration(
                      hintText: '0',
                      hintStyle: numStyle.copyWith(color: colors.textSecondary),
                      isCollapsed: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final v in const [1000.0, 5000.0, 10000.0]) ...[
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _add(v),
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: BorderRadius.circular(10)),
                    child: Text('+${NumberFormat('#,##0').format(v)}',
                        style: AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w700, color: colors.primary)),
                  ),
                ),
              ),
              if (v != 10000.0) const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 16),
        AppButton(label: 'Save', loading: _saving, onPressed: _saving ? null : _save),
      ],
    );
  }
}
