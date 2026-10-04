import 'package:flutter/material.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/layout/section_header.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/money/money_text.dart';
import '../widgets/progress/app_progress_bar.dart';
import '../widgets/progress/progress_ring.dart';
import 'package:material_symbols_icons/symbols.dart';

class BudgetSettingsScreen extends StatefulWidget {
  const BudgetSettingsScreen({super.key});

  @override
  State<BudgetSettingsScreen> createState() => _BudgetSettingsScreenState();
}

class _BudgetSettingsScreenState extends State<BudgetSettingsScreen> {
  final _overallCtrl = TextEditingController();
  final Map<String, TextEditingController> _catCtrls = {};
  late DateTime _month;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _month = context.read<TransactionProvider>().selectedMonth;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMonth());
  }

  TextEditingController _ctrl(String name) =>
      _catCtrls.putIfAbsent(name, () => TextEditingController());

  Future<void> _loadMonth() async {
    final auth = context.read<AuthProvider>();
    final provider = context.read<BudgetProvider>();
    if (auth.userId.isNotEmpty) await provider.fetchBudget(auth.userId, _month);
    if (!mounted) return;
    final budget = provider.budget;
    setState(() {
      _overallCtrl.text = budget != null && budget.overall > 0
          ? budget.overall.toStringAsFixed(0)
          : '';
      for (final c in _catCtrls.values) {
        c.clear();
      }
      for (final e
          in (budget?.categories ?? const <String, double>{}).entries) {
        _ctrl(e.key).text = e.value > 0 ? e.value.toStringAsFixed(0) : '';
      }
    });
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta, 1);
    final now = DateTime.now();
    if (next.isAfter(DateTime(now.year, now.month + 1, 1))) return;
    setState(() => _month = next);
    _loadMonth();
  }

  @override
  void dispose() {
    _overallCtrl.dispose();
    for (final c in _catCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final auth = context.read<AuthProvider>();
      final cats = <String, double>{
        for (final e in _catCtrls.entries)
          if (_num(e.value) > 0) e.key: _num(e.value),
      };
      await context.read<BudgetProvider>().saveBudget(
            userId: auth.userId,
            month: _month,
            overall: _num(_overallCtrl),
            categories: cats,
          );
      if (!mounted) return;
      showTopToast(
          context, 'Budget saved for ${DateFormat('MMMM').format(_month)}');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      showTopToast(context, 'Failed to save budget', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final symbol = context.watch<AuthProvider>().currencySymbol;
    final tx = context.watch<TransactionProvider>();
    final cats = context.watch<CategoryProvider>().allExpenseCategories;
    final budgetState = context.watch<BudgetProvider>();
    // A failed load must not show blank limits that Save would write over
    // the real budget.
    final loadFailed = budgetState.error != null && budgetState.budget == null;
    final spentByCat = tx.expensesByCategoryForMonth(_month);
    final spent = tx.totalForMonth(_month, 'expense');
    final now = DateTime.now();
    final canNext = _month.isBefore(DateTime(now.year, now.month + 1, 1));

    return AppScaffold(
      padHorizontal: false,
      // Pinned so Save is always reachable without scrolling past nine categories.
      bottomNav: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter, 8, AppSpacing.gutter, 12),
          child: AppButton(
              label: 'Save budget',
              loading: _saving,
              onPressed: _saving || loadFailed ? null : _save),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([_overallCtrl, ..._catCtrls.values]),
        builder: (context, _) {
          final overall = _num(_overallCtrl);
          final ratio = overall > 0 ? spent / overall : 0.0;
          final catSum =
              _catCtrls.values.fold<double>(0, (s, c) => s + _num(c));
          final daysLeft =
              DateTime(_month.year, _month.month + 1, 0).day - now.day;
          return ListView(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter, 6, AppSpacing.gutter, AppSpacing.xxxl),
            children: [
              Row(
                children: [
                  CircleIconButton(
                    icon: Symbols.arrow_back_rounded,
                    label: 'Back',
                    size: 40,
                    iconSize: 18,
                    onTap: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Budgets',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.screenTitle
                            .copyWith(fontSize: 30, color: colors.textPrimary)),
                  ),
                  Flexible(child: _monthPill(context, canNext)),
                ],
              ),
              const SizedBox(height: 18),
              if (loadFailed)
                ErrorState(
                  message: budgetState.error!,
                  onRetry: _loadMonth,
                )
              else ...[
                AppCard(
                  radius: AppRadius.xl,
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      ProgressRing(
                        value: ratio,
                        size: 124,
                        gradient: [
                          colors.primaryGradientEnd,
                          colors.budgetTone(ratio)
                        ],
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              overall > 0
                                  ? '${(ratio * 100).toStringAsFixed(1)}%'
                                  : '—',
                              style: AppTypography.titleLarge.copyWith(
                                  fontSize: 24, color: colors.textPrimary),
                            ),
                            Text('used',
                                style: AppTypography.bodySmall.copyWith(
                                    fontSize: 11, color: colors.textSecondary)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            OverlineText('Monthly budget',
                                style: AppTypography.overline
                                    .copyWith(color: colors.textSecondary)),
                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(symbol,
                                    style:
                                        AppTypography.moneyStyle(MoneySize.body)
                                            .copyWith(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                                color: colors.textSecondary)),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: TextField(
                                    controller: _overallCtrl,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                          RegExp(r'[0-9.]'))
                                    ],
                                    cursorColor: colors.lavender,
                                    style: AppTypography.moneyStyle(
                                            MoneySize.headline)
                                        .copyWith(
                                            fontSize: 28,
                                            color: colors.textPrimary),
                                    decoration: InputDecoration(
                                      hintText: 'No limit',
                                      hintStyle: AppTypography.moneyStyle(
                                              MoneySize.headline)
                                          .copyWith(
                                              fontSize: 28,
                                              color: colors.textDisabled),
                                      isCollapsed: true,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            RichText(
                              text: TextSpan(
                                style: AppTypography.bodySmall
                                    .copyWith(color: colors.textSecondary),
                                children: [
                                  TextSpan(
                                    text: AppMoneyFormat.currency(symbol, spent,
                                        decimalDigits: 0),
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary),
                                  ),
                                  const TextSpan(text: ' spent'),
                                ],
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              overall <= 0
                                  ? 'Set a limit to track this month'
                                  : ratio >= 1
                                      ? 'Over by ${AppMoneyFormat.currency(symbol, spent - overall, decimalDigits: 0)}'
                                      : '${AppMoneyFormat.currency(symbol, overall - spent, decimalDigits: 0)} left \u00b7 $daysLeft days to go',
                              style: AppTypography.bodySmall.copyWith(
                                  color: ratio >= 1
                                      ? colors.danger
                                      : colors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Semantics(
                      header: true,
                      label: 'By category',
                      excludeSemantics: true,
                      child: Text('BY CATEGORY',
                          style: AppTypography.labelSmall.copyWith(
                              letterSpacing: 1.2, color: colors.textSecondary)),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text('Leave empty for no limit',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: AppTypography.bodySmall.copyWith(
                              fontSize: 12, color: colors.textSecondary)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                for (var i = 0; i < cats.length; i++)
                  _categoryRow(context, cats[i],
                      spentByCat[cats[i]['name'] as String] ?? 0, symbol,
                      last: i == cats.length - 1),
                if (overall > 0 && catSum > overall) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.gold.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Symbols.warning_rounded,
                            size: 18, color: colors.gold),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Category limits add up to ${AppMoneyFormat.currency(symbol, catSum, decimalDigits: 0)}, which is more than your monthly limit.',
                            style: AppTypography.bodySmall
                                .copyWith(color: colors.gold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _monthPill(BuildContext context, bool canNext) {
    final colors = context.colors;
    return Container(
      // No fixed height: the 48dp arrows set it.
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: colors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _arrow(context, Symbols.chevron_left_rounded, 'Previous month',
              () => _shiftMonth(-1)),
          Flexible(
            child: Text(DateFormat('MMMM').format(_month),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMedium
                    .copyWith(color: colors.textPrimary)),
          ),
          _arrow(context, Symbols.chevron_right_rounded, 'Next month',
              canNext ? () => _shiftMonth(1) : null),
        ],
      ),
    );
  }

  Widget _arrow(
      BuildContext context, IconData icon, String label, VoidCallback? onTap) {
    final colors = context.colors;
    return Tappable(
      label: label,
      onTap: onTap,
      radius: 24,
      child: Icon(icon,
          size: 18,
          color: onTap == null ? colors.textDisabled : colors.textSecondary),
    );
  }

  Widget _categoryRow(BuildContext context, Map<String, dynamic> cat,
      double spent, String symbol,
      {required bool last}) {
    final colors = context.colors;
    final name = cat['name'] as String;
    final ctrl = _ctrl(name);
    final limit = _num(ctrl);
    final ratio = limit > 0 ? spent / limit : 0.0;
    final over = limit > 0 && ratio >= 1;
    final near = limit > 0 && ratio >= 0.8 && !over;
    final tone = colors.budgetTone(ratio);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom:
                    BorderSide(color: colors.border.withValues(alpha: 0.7))),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CategoryIcon(
                  icon: getCategoryIcon(cat['icon'] as String),
                  color: Color(cat['color'] as int),
                  size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelLarge
                        .copyWith(color: colors.textPrimary)),
              ),
              SizedBox(
                width: 112,
                child: TextField(
                  controller: ctrl,
                  textAlign: TextAlign.right,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
                  ],
                  cursorColor: colors.lavender,
                  style: AppTypography.moneyStyle(MoneySize.body)
                      .copyWith(fontSize: 14, color: colors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'No limit',
                    hintStyle: AppTypography.moneyStyle(MoneySize.body)
                        .copyWith(fontSize: 14, color: colors.textDisabled),
                    isDense: true,
                    filled: true,
                    fillColor: colors.surfaceVariant,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 11),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        borderSide: BorderSide(color: colors.border)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        borderSide: BorderSide(color: colors.border)),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        borderSide: BorderSide(color: colors.ring)),
                  ),
                ),
              ),
            ],
          ),
          if (limit > 0) ...[
            const SizedBox(height: 10),
            AppProgressBar(
              value: ratio,
              color: tone,
              gradient: over || near ? null : colors.pillGradient,
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (over || near) ...[
                        Icon(Symbols.warning_rounded, size: 13, color: tone),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          over
                              ? 'Over by ${AppMoneyFormat.currency(symbol, spent - limit, decimalDigits: 0)}'
                              : near
                                  ? 'Near limit \u00b7 ${AppMoneyFormat.currency(symbol, limit - spent, decimalDigits: 0)} left'
                                  : 'On track \u00b7 ${AppMoneyFormat.currency(symbol, limit - spent, decimalDigits: 0)} left',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(
                              fontSize: 12,
                              color:
                                  over || near ? tone : colors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
                Text('${(ratio * 100).round()}%',
                    style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        color: colors.textSecondary,
                        fontFeatures: AppTypography.tabular)),
              ],
            ),
          ] else if (spent > 0) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${AppMoneyFormat.currency(symbol, spent, decimalDigits: 0)} spent this month',
                style: AppTypography.bodySmall
                    .copyWith(fontSize: 12, color: colors.textSecondary),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
