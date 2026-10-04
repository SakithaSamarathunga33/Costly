import 'package:flutter/material.dart';
import '../widgets/feedback/tappable.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../models/savings_goal_model.dart';
import '../providers/auth_provider.dart';
import '../providers/savings_goal_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../widgets/app_animations.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/money_text.dart';
import '../widgets/progress/progress_ring.dart';
import '../widgets/root_back_handler.dart';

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

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final provider = context.watch<SavingsGoalProvider>();
    final auth = context.watch<AuthProvider>();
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

    return RootBackHandler(
      child: Scaffold(
        backgroundColor: colors.background,
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: provider.isLoading && goals.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : provider.error != null && goals.isEmpty
                      ? Center(
                          child: ErrorState(
                            message: provider.error!,
                            onRetry: () => provider.fetchGoals(auth.userId),
                          ),
                        )
                      : goals.isEmpty
                          ? Center(
                              child: ListView(
                                shrinkWrap: true,
                                children: [
                                  EmptyState(
                                    icon: Symbols.savings_rounded,
                                    title: 'No savings goals yet',
                                    subtitle:
                                        'Set a target and watch\nthe ring close.',
                                    actionLabel: 'Create a goal',
                                    onAction: () =>
                                        _showAddSheet(context, auth.userId),
                                  )
                                ],
                              ),
                            )
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.gutter,
                                  6,
                                  AppSpacing.gutter,
                                  AppSpacing.huge),
                              children: staggered([
                                _header(context, saved, goals.length, symbol,
                                    auth.userId),
                                const SizedBox(height: 18),
                                if (featured != null)
                                  _featuredCard(context, featured, symbol),
                                if (rest.isNotEmpty) const SizedBox(height: 6),
                                for (final g in rest)
                                  _goalRow(context, g, symbol),
                              ]),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, double saved, int count, String symbol,
      String userId) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          // Goals left the nav bar, so it needs its own way back.
          CircleIconButton(
            icon: Symbols.arrow_back_rounded,
            label: 'Back',
            size: 40,
            iconSize: 18,
            onTap: () => Navigator.maybePop(context),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('My goals',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.screenTitle
                        .copyWith(fontSize: 28, color: colors.textPrimary)),
                const SizedBox(height: 4),
                Text(
                  '${AppMoneyFormat.currency(symbol, saved, decimalDigits: 0)} saved across $count goal${count == 1 ? '' : 's'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium
                      .copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          CircleIconButton(
            icon: Symbols.add_rounded,
            label: 'Add savings goal',
            gradient: true,
            onTap: () => _showAddSheet(context, userId),
          ),
        ],
      ),
    );
  }

  /// Hero for the goal closest to done: big ring, milestone chip, the three
  /// figures that matter and the contribute button.
  Widget _featuredCard(
      BuildContext context, SavingsGoalModel goal, String symbol) {
    final colors = context.colors;
    final milestone = _milestone(goal);
    final remaining =
        (goal.targetAmount - goal.savedAmount).clamp(0, double.infinity);
    return AppCard(
      radius: AppRadius.xl,
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(getCategoryIcon(goal.icon),
                    size: 20, color: colors.lavender),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(goal.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleMedium
                            .copyWith(color: colors.textPrimary)),
                    const SizedBox(height: 2),
                    Text(
                      goal.deadline == null
                          ? 'No deadline'
                          : 'Target ${DateFormat('MMMM yyyy').format(goal.deadline!)}',
                      style: AppTypography.bodySmall
                          .copyWith(fontSize: 12, color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              if (milestone != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: colors.gold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(milestone.$2, size: 12, color: colors.gold),
                      const SizedBox(width: 5),
                      Text(milestone.$1,
                          style: AppTypography.bodySmall.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.gold)),
                    ],
                  ),
                ),
              _menu(context, goal),
            ],
          ),
          const SizedBox(height: 16),
          ProgressRing(
            value: goal.progressPercent / 100,
            size: 184,
            particles: goal.progressPercent >= 50,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${goal.progressPercent.round()}%',
                    style: AppTypography.titleLarge
                        .copyWith(fontSize: 38, color: colors.textPrimary)),
                Text('saved',
                    style: AppTypography.bodySmall
                        .copyWith(fontSize: 12, color: colors.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppMoneyFormat.currency(symbol, goal.savedAmount,
                    decimalDigits: 0),
                style: AppTypography.moneyStyle(MoneySize.headline)
                    .copyWith(fontSize: 20, color: colors.textPrimary),
              ),
              Text(
                'of ${AppMoneyFormat.currency(symbol, goal.targetAmount, decimalDigits: 0)}',
                style: AppTypography.bodySmall
                    .copyWith(color: colors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                _stat(
                    context,
                    'Target',
                    AppMoneyFormat.currency(symbol, goal.targetAmount,
                        decimalDigits: 0)),
                _divider(context),
                _stat(
                    context,
                    'Remaining',
                    AppMoneyFormat.currency(symbol, remaining.toDouble(),
                        decimalDigits: 0)),
                _divider(context),
                _stat(
                    context,
                    'Target date',
                    goal.deadline == null
                        ? '—'
                        : DateFormat('MMM yyyy').format(goal.deadline!)),
              ],
            ),
          ),
          if (!goal.isCompleted) ...[
            const SizedBox(height: 18),
            AppButton(
              label: 'Add savings',
              icon: Symbols.add_rounded,
              onPressed: () => _showContributeSheet(context, goal, symbol),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stat(BuildContext context, String label, String value) {
    final colors = context.colors;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: AppTypography.bodySmall
                    .copyWith(fontSize: 12, color: colors.textSecondary)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value,
                  style: AppTypography.moneyStyle(MoneySize.body)
                      .copyWith(color: colors.textPrimary)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _divider(BuildContext context) =>
      Container(width: 1, height: 46, color: context.colors.border);

  /// Compact row: a 52px ring with the goal glyph inside it.
  Widget _goalRow(BuildContext context, SavingsGoalModel goal, String symbol) {
    final colors = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: () => setState(() => _featuredId = goal.id),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          border: Border(
              bottom: BorderSide(color: colors.border.withValues(alpha: 0.7))),
        ),
        child: Row(
          children: [
            ProgressRing(
              value: goal.progressPercent / 100,
              size: 52,
              gradient: [colors.primaryGradientEnd, colors.primary],
              child: Icon(getCategoryIcon(goal.icon),
                  size: 20, color: colors.lavender),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(goal.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelLarge
                          .copyWith(color: colors.textPrimary)),
                  const SizedBox(height: 3),
                  Text(
                    '${AppMoneyFormat.currency(symbol, goal.savedAmount, decimalDigits: 0)} of ${AppMoneyFormat.currency(symbol, goal.targetAmount, decimalDigits: 0)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall
                        .copyWith(color: colors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${goal.progressPercent.round()}%',
                    style: AppTypography.moneyStyle(MoneySize.body)
                        .copyWith(color: colors.textPrimary)),
                const SizedBox(height: 3),
                Text(
                  goal.deadline == null
                      ? 'No deadline'
                      : DateFormat('MMM yyyy').format(goal.deadline!),
                  style: AppTypography.bodySmall
                      .copyWith(fontSize: 12, color: colors.textSecondary),
                ),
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
      tooltip: 'More',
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
        await provider.deleteGoal(goal.id);
        if (context.mounted) showTopToast(context, '${goal.name} deleted');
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
      child: _AddGoalForm(userId: userId),
    );
  }

  void _showContributeSheet(
      BuildContext context, SavingsGoalModel goal, String symbol) {
    showAppBottomSheet<void>(
      context,
      title: 'Add to ${goal.name}',
      subtitle:
          '${AppMoneyFormat.currency(symbol, goal.savedAmount)} of ${AppMoneyFormat.currency(symbol, goal.targetAmount)} saved \u00b7 ${goal.progressPercent.round()}%',
      child: _ContributeForm(goal: goal, symbol: symbol),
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
  int _color = 0xFF6C43A8;
  DateTime? _deadline;
  bool _saving = false;

  static const _icons = [
    'savings',
    'flight',
    'home',
    'laptop',
    'directions_car',
    'fitness_center',
    'school',
    'card_giftcard',
    'favorite',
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
          child: Text(t,
              style: AppTypography.labelMedium
                  .copyWith(color: colors.textSecondary)),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(
            label: 'Goal name', controller: _nameCtrl, hint: 'e.g. Vacation'),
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
              Tappable(
                label: ic.replaceAll('_', ' '),
                selected: _icon == ic,
                onTap: () => setState(() => _icon = ic),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _icon == ic ? null : colors.surfaceVariant,
                    gradient: _icon == ic ? colors.pillGradient : null,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(getCategoryIcon(ic),
                      color: _icon == ic ? Colors.white : colors.textSecondary,
                      size: 22),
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
            for (final (i, c) in kColorPool.indexed)
              Tappable(
                label: 'Color ${i + 1}',
                selected: _color == c,
                radius: 24,
                onTap: () => setState(() => _color = c),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Color(c),
                    shape: BoxShape.circle,
                    border: _color == c
                        ? Border.all(color: colors.textPrimary, width: 2.5)
                        : null,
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
                Icon(Symbols.calendar_today_rounded,
                    size: 18, color: colors.textSecondary),
                const SizedBox(width: 8),
                Text(
                  _deadline == null
                      ? 'Optional'
                      : DateFormat('d MMM yyyy').format(_deadline!),
                  style: AppTypography.bodyLarge.copyWith(
                    fontSize: 14,
                    color: _deadline == null
                        ? colors.textSecondary
                        : colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
            label: 'Create goal',
            loading: _saving,
            onPressed: _saving ? null : _save),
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
        _amountCtrl.text = next == next.roundToDouble()
            ? next.toStringAsFixed(0)
            : next.toString();
      });

  Future<void> _save() async {
    final amount = _amount;
    if (amount <= 0) {
      showTopToast(context, 'Enter a valid amount', isError: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final reached =
          widget.goal.savedAmount + amount >= widget.goal.targetAmount;
      await context
          .read<SavingsGoalProvider>()
          .contribute(widget.goal.id, amount);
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
          decoration: BoxDecoration(
              color: colors.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadius.lg)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(widget.symbol,
                  style: AppTypography.labelLarge
                      .copyWith(fontSize: 18, color: colors.textSecondary)),
              const SizedBox(width: 5),
              IntrinsicWidth(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 60),
                  child: TextField(
                    controller: _amountCtrl,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    textAlign: TextAlign.center,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                    ],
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
                child: Tappable(
                  label: 'Add ${NumberFormat('#,##0').format(v)}',
                  onTap: () => _add(v),
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: colors.surfaceVariant,
                        borderRadius: BorderRadius.circular(AppRadius.sm)),
                    child: Text('+${NumberFormat('#,##0').format(v)}',
                        style: AppTypography.labelMedium.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary)),
                  ),
                ),
              ),
              if (v != 10000.0) const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 16),
        AppButton(
            label: 'Save', loading: _saving, onPressed: _saving ? null : _save),
      ],
    );
  }
}
