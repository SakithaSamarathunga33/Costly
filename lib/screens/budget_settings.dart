import 'package:flutter/material.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/layout/section_header.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/profile_provider.dart';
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
    final auth = context.read<ProfileProvider>();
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
      final auth = context.read<ProfileProvider>();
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

  /// Icon, word and ink for a budget ratio, so the state never rests on
  /// colour alone. Gold is too light as ink on white, hence the amber.
  (IconData, String, Color) _status(AppColors colors, double ratio,
      {required bool hasLimit}) {
    if (!hasLimit) {
      return (Symbols.info_rounded, 'No limit', colors.textSecondary);
    }
    if (ratio >= 1) {
      return (Symbols.error_rounded, 'Over budget', colors.danger);
    }
    if (ratio >= 0.8) {
      return (
        Symbols.warning_rounded,
        'Near limit',
        colors.isDark ? colors.gold : const Color(0xFFD97706)
      );
    }
    return (Symbols.check_circle_rounded, 'On track', colors.lavender);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final symbol = context.watch<ProfileProvider>().currencySymbol;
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
              trailingArrow: true,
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _monthPill(context, canNext),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Budgets',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.screenTitle
                            .copyWith(fontSize: 30, color: colors.textPrimary)),
                    Text('Set limits and track your spending',
                        style: AppTypography.bodyMedium
                            .copyWith(color: colors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (loadFailed)
                ErrorState(
                  message: budgetState.error!,
                  onRetry: _loadMonth,
                )
              else ...[
                _overallCard(context, symbol, spent, overall, ratio, daysLeft),
                const SizedBox(height: 24),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OverlineText('By category',
                        style: AppTypography.labelSmall.copyWith(
                            letterSpacing: 1.2, color: colors.textSecondary)),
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
                const SizedBox(height: 12),
                for (final cat in cats)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _categoryCard(context, cat,
                        spentByCat[cat['name'] as String] ?? 0, symbol),
                  ),
                if (overall > 0 && catSum > overall) ...[
                  const SizedBox(height: 4),
                  _overAllocated(context, symbol, catSum),
                ],
              ],
            ],
          );
        },
      ),
    );
  }

  /// The tinted hero: ring, the editable monthly limit, status, then spent
  /// and what is left side by side.
  Widget _overallCard(BuildContext context, String symbol, double spent,
      double overall, double ratio, int daysLeft) {
    final colors = context.colors;
    final hasLimit = overall > 0;
    final over = hasLimit && ratio >= 1;
    final (statusIcon, statusWord, statusInk) =
        _status(colors, ratio, hasLimit: hasLimit);
    final moneyLarge = AppTypography.moneyStyle(MoneySize.headline)
        .copyWith(fontSize: 28, color: colors.textPrimary);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
            colors.primary.withValues(alpha: colors.isDark ? 0.12 : 0.06),
            colors.surface),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.border),
        boxShadow: AppShadows.card(colors),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ProgressRing(
                value: ratio,
                size: 112,
                gradient: [colors.primaryGradientEnd, colors.budgetTone(ratio)],
                // Fixed ring, so large text scales down inside it.
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          hasLimit
                              ? '${(ratio * 100).toStringAsFixed(1)}%'
                              : '—',
                          maxLines: 1,
                          style: AppTypography.titleLarge.copyWith(
                              fontSize: 22, color: colors.textPrimary),
                        ),
                        Text('used',
                            maxLines: 1,
                            style: AppTypography.bodySmall.copyWith(
                                fontSize: 11, color: colors.textSecondary)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OverlineText('Monthly budget',
                        style: AppTypography.labelSmall.copyWith(
                            letterSpacing: 1.2, color: colors.textSecondary)),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(symbol,
                            style: AppTypography.moneyStyle(MoneySize.body)
                                .copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: colors.textSecondary)),
                        const SizedBox(width: 5),
                        Expanded(
                          child: TextField(
                            controller: _overallCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9.]'))
                            ],
                            cursorColor: colors.lavender,
                            style: moneyLarge,
                            decoration: InputDecoration(
                              hintText: 'No limit',
                              hintStyle: moneyLarge.copyWith(
                                  color: colors.textDisabled),
                              isCollapsed: true,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Hints that the figure is editable; the field has no box.
                        Icon(Symbols.edit_rounded,
                            size: 16, color: colors.lavender),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: statusInk.withValues(
                                alpha: colors.isDark ? 0.16 : 0.10),
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(statusIcon, size: 14, color: statusInk),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(statusWord,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.labelMedium.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: statusInk)),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          hasLimit
                              ? '$daysLeft days to go'
                              : 'Set a limit to track this month',
                          style: AppTypography.bodySmall
                              .copyWith(color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Divider(height: 1, thickness: 1, color: colors.border),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _figure(
                    context,
                    'Spent',
                    AppMoneyFormat.currency(symbol, spent, decimalDigits: 0),
                    Symbols.receipt_long_rounded,
                    colors.info,
                    colors.textPrimary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: over
                    ? _figure(
                        context,
                        'Over by',
                        AppMoneyFormat.currency(symbol, spent - overall,
                            decimalDigits: 0),
                        Symbols.trending_up_rounded,
                        colors.danger,
                        colors.danger)
                    : _figure(
                        context,
                        'Left',
                        hasLimit
                            ? AppMoneyFormat.currency(symbol, overall - spent,
                                decimalDigits: 0)
                            : '—',
                        Symbols.savings_rounded,
                        colors.lavender,
                        colors.textPrimary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// One stat column: tinted circle icon, label and the figure.
  Widget _figure(BuildContext context, String label, String value,
      IconData icon, Color tone, Color ink) {
    final colors = context.colors;
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: tone.withValues(alpha: colors.isDark ? 0.18 : 0.12),
          ),
          child: Icon(icon, size: 20, color: tone),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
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
                child: Text(value,
                    style: AppTypography.moneyStyle(MoneySize.headline)
                        .copyWith(fontSize: 20, color: ink)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _overAllocated(BuildContext context, String symbol, double catSum) {
    final colors = context.colors;
    final amber = colors.isDark ? colors.gold : const Color(0xFFD97706);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.gold.withValues(alpha: colors.isDark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: amber.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.warning_rounded, size: 18, color: amber),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Category limits add up to ${AppMoneyFormat.currency(symbol, catSum, decimalDigits: 0)}, which is more than your monthly limit.',
              style:
                  AppTypography.bodySmall.copyWith(color: colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _monthPill(BuildContext context, bool canNext) {
    final colors = context.colors;
    return Container(
      // No fixed height: the 48dp arrows set it.
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _arrow(context, Symbols.chevron_left_rounded, 'Previous month',
              () => _shiftMonth(-1)),
          Icon(Symbols.calendar_month_rounded,
              size: 16, color: colors.lavender),
          const SizedBox(width: 6),
          Flexible(
            child: Text(DateFormat('MMMM yyyy').format(_month),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMedium.copyWith(
                    fontWeight: FontWeight.w600, color: colors.textPrimary)),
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

  /// One category: icon, name, spent against its limit and an editable
  /// limit, then a bar in the budget tone with a status line.
  Widget _categoryCard(BuildContext context, Map<String, dynamic> cat,
      double spent, String symbol) {
    final colors = context.colors;
    final name = cat['name'] as String;
    final ctrl = _ctrl(name);
    final limit = _num(ctrl);
    final ratio = limit > 0 ? spent / limit : 0.0;
    final over = limit > 0 && ratio >= 1;
    final near = limit > 0 && ratio >= 0.8 && !over;
    final (statusIcon, _, statusInk) =
        _status(colors, ratio, hasLimit: limit > 0);
    String money(double v) =>
        AppMoneyFormat.currency(symbol, v, decimalDigits: 0);
    final fieldBorder = OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: BorderSide(color: colors.border));
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              CategoryIcon(
                  icon: getCategoryIcon(cat['icon'] as String),
                  color: Color(cat['color'] as int),
                  size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLarge.copyWith(
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary)),
                    const SizedBox(height: 2),
                    Text(
                      limit > 0
                          ? '${money(spent)} of ${money(limit)}'
                          : spent > 0
                              ? '${money(spent)} spent this month'
                              : 'Nothing spent yet',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall.copyWith(
                          color: colors.textSecondary,
                          fontFeatures: AppTypography.tabular),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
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
                        horizontal: 12, vertical: 13),
                    border: fieldBorder,
                    enabledBorder: fieldBorder,
                    focusedBorder: fieldBorder.copyWith(
                        borderSide: BorderSide(color: colors.ring)),
                  ),
                ),
              ),
            ],
          ),
          if (limit > 0) ...[
            const SizedBox(height: 14),
            AppProgressBar(
                value: ratio, color: budgetColor(colors, ratio), height: 6),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(statusIcon, size: 14, color: statusInk),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    over
                        ? 'Over by ${money(spent - limit)}'
                        : near
                            ? 'Near limit · ${money(limit - spent)} left'
                            : 'On track · ${money(limit - spent)} left',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(
                        fontSize: 12,
                        fontWeight:
                            over || near ? FontWeight.w600 : FontWeight.w400,
                        color: over || near ? statusInk : colors.textSecondary),
                  ),
                ),
                const SizedBox(width: 8),
                Text('${(ratio * 100).round()}%',
                    style: AppTypography.moneyStyle(MoneySize.body)
                        .copyWith(fontSize: 13, color: colors.textPrimary)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
