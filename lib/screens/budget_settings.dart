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
import '../widgets/layout/aurora_page_header.dart';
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

  String _money(String symbol, double v) =>
      AppMoneyFormat.currency(symbol, v, decimalDigits: 0);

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
      // The key figure follows the limit as it is typed.
      aurora: ListenableBuilder(
        listenable: _overallCtrl,
        builder: (context, _) {
          final overall = _num(_overallCtrl);
          final hasFigure = overall > 0 && !loadFailed;
          final over = spent >= overall;
          return AuroraPageHeader(
            title: 'Budget',
            subtitle: 'Set limits and track your spending',
            figure: hasFigure
                ? _money(symbol, over ? spent - overall : overall - spent)
                : null,
            figureCaption: over ? 'over budget' : 'left',
          );
        },
      ),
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
          // Days to go only mean something for the month in progress.
          final isThisMonth =
              _month.year == now.year && _month.month == now.month;
          final daysLeft = isThisMonth
              ? DateTime(_month.year, _month.month + 1, 0).day - now.day
              : null;
          return ListView(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter, 4, AppSpacing.gutter, AppSpacing.xxxl),
            children: [
              if (loadFailed) ...[
                _monthPill(context, canNext),
                const SizedBox(height: 16),
                ErrorState(
                  message: budgetState.error!,
                  onRetry: _loadMonth,
                ),
              ] else ...[
                _overallCard(
                    context, symbol, spent, overall, ratio, daysLeft, canNext),
                const SizedBox(height: 24),
                const SectionHeader(label: 'By category'),
                Text('Leave a limit empty for no limit',
                    style: AppTypography.bodySmall
                        .copyWith(color: colors.textSecondary)),
                const SizedBox(height: 12),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final (i, cat) in cats.indexed) ...[
                        if (i > 0)
                          Divider(
                              height: 1,
                              thickness: 1,
                              indent: 16,
                              endIndent: 16,
                              color: colors.border),
                        _categoryRow(context, cat,
                            spentByCat[cat['name'] as String] ?? 0, symbol),
                      ],
                    ],
                  ),
                ),
                if (overall > 0 && catSum > overall) ...[
                  const SizedBox(height: 12),
                  _overAllocated(context, symbol, catSum),
                ],
              ],
            ],
          );
        },
      ),
    );
  }

  /// The month's card, as on the board: the ring with Spent and Left beside
  /// it, the editable monthly limit with its status, then the month pill.
  Widget _overallCard(BuildContext context, String symbol, double spent,
      double overall, double ratio, int? daysLeft, bool canNext) {
    final colors = context.colors;
    final hasLimit = overall > 0;
    final over = hasLimit && ratio >= 1;
    final (statusIcon, statusWord, statusInk) =
        _status(colors, ratio, hasLimit: hasLimit);
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ProgressRing(
                value: ratio,
                size: 112,
                gradient: [colors.primaryGradientEnd, colors.budgetTone(ratio)],
                semanticLabel: hasLimit
                    ? '${(ratio * 100).round()}% of the monthly budget used'
                    : 'No monthly limit',
                // Fixed ring, so large text scales down inside it.
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          hasLimit ? '${(ratio * 100).round()}%' : '—',
                          maxLines: 1,
                          style: AppTypography.moneyStyle(MoneySize.headline)
                              .copyWith(
                                  fontSize: 24, color: colors.textPrimary),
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
              const SizedBox(width: 16),
              Container(width: 1, height: 88, color: colors.border),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _figure(context, 'Spent', _money(symbol, spent),
                        colors.textPrimary),
                    const SizedBox(height: 12),
                    over
                        ? _figure(context, 'Over by',
                            _money(symbol, spent - overall), colors.danger)
                        : _figure(
                            context,
                            'Left',
                            hasLimit ? _money(symbol, overall - spent) : '—',
                            colors.textPrimary),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, thickness: 1, color: colors.border),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text('Monthly limit',
                    style: AppTypography.labelLarge.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary)),
              ),
              const SizedBox(width: 12),
              _limitField(context, _overallCtrl, 'Monthly limit', width: 140),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color:
                      statusInk.withValues(alpha: colors.isDark ? 0.16 : 0.10),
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
                              fontWeight: FontWeight.w600, color: statusInk)),
                    ),
                  ],
                ),
              ),
              if (!hasLimit)
                Text('Set a limit to track this month',
                    style: AppTypography.bodySmall
                        .copyWith(color: colors.textSecondary))
              else if (daysLeft != null)
                Text('$daysLeft days to go',
                    style: AppTypography.bodySmall
                        .copyWith(color: colors.textSecondary)),
            ],
          ),
          const SizedBox(height: 16),
          _monthPill(context, canNext),
        ],
      ),
    );
  }

  /// One stat: label over the figure, which shrinks rather than wraps.
  Widget _figure(BuildContext context, String label, String value, Color ink) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                AppTypography.bodySmall.copyWith(color: colors.textSecondary)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value,
              style: AppTypography.moneyStyle(MoneySize.headline)
                  .copyWith(fontSize: 20, color: ink)),
        ),
      ],
    );
  }

  /// A boxed amount field; empty means no limit.
  Widget _limitField(
      BuildContext context, TextEditingController ctrl, String label,
      {double width = 112}) {
    final colors = context.colors;
    final fieldBorder = OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: BorderSide(color: colors.border));
    final style = AppTypography.moneyStyle(MoneySize.body)
        .copyWith(fontSize: 14, color: colors.textPrimary);
    // Grows with the text so a long figure is not clipped at 2x.
    final grow =
        (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 1.6);
    return SizedBox(
      width: width * grow,
      child: Semantics(
        label: label,
        child: TextField(
          controller: ctrl,
          textAlign: TextAlign.right,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))
          ],
          cursorColor: colors.lavender,
          style: style,
          decoration: InputDecoration(
            hintText: 'No limit',
            hintStyle: style.copyWith(color: colors.textDisabled),
            isDense: true,
            filled: true,
            fillColor: colors.surfaceVariant,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            border: fieldBorder,
            enabledBorder: fieldBorder,
            focusedBorder: fieldBorder.copyWith(
                borderSide: BorderSide(color: colors.ring)),
          ),
        ),
      ),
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
              'Category limits add up to ${_money(symbol, catSum)}, which is more than your monthly limit.',
              style:
                  AppTypography.bodySmall.copyWith(color: colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  /// Full-width month pill: the month in the middle, arrows either side.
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
        children: [
          _arrow(context, Symbols.chevron_left_rounded, 'Previous month',
              () => _shiftMonth(-1)),
          Icon(Symbols.calendar_month_rounded,
              size: 18, color: colors.lavender),
          const SizedBox(width: 8),
          Expanded(
            child: Text(DateFormat('MMMM yyyy').format(_month),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelLarge.copyWith(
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
          size: 20,
          color: onTap == null ? colors.textDisabled : colors.textSecondary),
    );
  }

  /// One category row in the shared card: icon, name and status, spent over
  /// the editable limit, then a bar in the budget tone.
  Widget _categoryRow(BuildContext context, Map<String, dynamic> cat,
      double spent, String symbol) {
    final colors = context.colors;
    final name = cat['name'] as String;
    final ctrl = _ctrl(name);
    final limit = _num(ctrl);
    final ratio = limit > 0 ? spent / limit : 0.0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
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
                    _rowStatus(context, spent, limit, ratio, symbol),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // As wide as the field: a big figure at 2x text shrinks
                  // instead of squeezing the name.
                  SizedBox(
                    width: 112 *
                        (MediaQuery.textScalerOf(context).scale(14) / 14)
                            .clamp(1.0, 1.6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text('${_money(symbol, spent)} /',
                          style: AppTypography.moneyStyle(MoneySize.body)
                              .copyWith(
                                  fontSize: 13, color: colors.textPrimary)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  _limitField(context, ctrl, 'Limit for $name'),
                ],
              ),
            ],
          ),
          if (limit > 0) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 52),
              child: AppProgressBar(
                  value: ratio, color: budgetColor(colors, ratio), height: 6),
            ),
          ],
        ],
      ),
    );
  }

  /// The line under a category name: its share, then the state in an icon
  /// and a word once it nears or passes the limit, never colour alone.
  Widget _rowStatus(BuildContext context, double spent, double limit,
      double ratio, String symbol) {
    final colors = context.colors;
    final small = AppTypography.bodySmall.copyWith(
        color: colors.textSecondary, fontFeatures: AppTypography.tabular);
    if (limit <= 0) {
      return Text(spent > 0 ? 'No limit' : 'Nothing spent yet', style: small);
    }
    final over = ratio >= 1;
    final near = ratio >= 0.8 && !over;
    final (statusIcon, _, statusInk) = _status(colors, ratio, hasLimit: true);
    final pct = '${(ratio * 100).round()}%';
    if (!over && !near) {
      return Text('$pct · ${_money(symbol, limit - spent)} left', style: small);
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 4,
      runSpacing: 2,
      children: [
        Text('$pct ·', style: small),
        Icon(statusIcon, size: 14, color: statusInk),
        Text(over ? 'Over by ${_money(symbol, spent - limit)}' : 'Near limit',
            style:
                small.copyWith(fontWeight: FontWeight.w600, color: statusInk)),
      ],
    );
  }
}
