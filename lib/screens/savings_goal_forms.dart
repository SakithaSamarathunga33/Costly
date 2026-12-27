import 'package:flutter/material.dart';
import '../widgets/feedback/tappable.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../models/savings_goal_model.dart';
import '../providers/savings_goal_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/own_picture.dart';
import '../models/custom_bank.dart' show isOwnPicture;
import '../widgets/money/money_text.dart';

// The New goal and Add money sheets, moved out of savings_goals_screen.dart.

class AddGoalForm extends StatefulWidget {
  final String userId;
  const AddGoalForm({super.key, required this.userId});

  @override
  State<AddGoalForm> createState() => _AddGoalFormState();
}

class _AddGoalFormState extends State<AddGoalForm> {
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
            OwnPictureTile(
                size: 44, onPicked: (name) => setState(() => _icon = name)),
            for (final ic in [if (isOwnPicture(_icon)) _icon, ..._icons])
              Tappable(
                label: isOwnPicture(ic)
                    ? 'Your own picture'
                    : ic.replaceAll('_', ' '),
                selected: _icon == ic,
                onTap: () => setState(() => _icon = ic),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    // Selected: the brand tint and a lavender ring, no
                    // gradient (controls never carry the brand gradient).
                    color: _icon == ic
                        ? colors.primaryContainer
                        : colors.surfaceVariant,
                    border: _icon == ic
                        ? Border.all(color: colors.lavender, width: 2)
                        : null,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Center(
                    child: categoryArt(context, getCategoryIcon(ic), 26) ??
                        Icon(getCategoryIcon(ic),
                            color: _icon == ic
                                ? colors.lavender
                                : colors.textSecondary,
                            size: 22),
                  ),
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
          borderRadius: BorderRadius.circular(AppRadius.sm),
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
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Icon(Symbols.calendar_today_rounded,
                    size: 18, color: colors.lavender),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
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
                ),
                Icon(Symbols.chevron_right_rounded,
                    size: 20, color: colors.textSecondary),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
            label: 'Create goal',
            loading: _saving,
            trailingArrow: true,
            onPressed: _saving ? null : _save),
      ],
    );
  }
}

class ContributeForm extends StatefulWidget {
  final SavingsGoalModel goal;
  final String symbol;
  const ContributeForm({super.key, required this.goal, required this.symbol});

  @override
  State<ContributeForm> createState() => _ContributeFormState();
}

class _ContributeFormState extends State<ContributeForm> {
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
            color: Color.alphaBlend(
                colors.primary.withValues(alpha: colors.isDark ? 0.12 : 0.06),
                colors.surface),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: colors.border),
          ),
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
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(color: colors.border),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('+${NumberFormat('#,##0').format(v)}',
                          style: AppTypography.labelMedium.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.lavender)),
                    ),
                  ),
                ),
              ),
              if (v != 10000.0) const SizedBox(width: 8),
            ],
          ],
        ),
        const SizedBox(height: 16),
        AppButton(
            label: 'Save',
            loading: _saving,
            trailingArrow: true,
            onPressed: _saving ? null : _save),
      ],
    );
  }
}
