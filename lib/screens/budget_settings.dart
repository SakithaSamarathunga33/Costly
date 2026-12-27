import 'dart:math' as math;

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
import '../widgets/layout/moon_disc.dart';
import '../widgets/layout/open_list.dart';
import '../widgets/money/moon_hero.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/aurora_page_header.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/money/money_text.dart';
import '../widgets/progress/app_progress_bar.dart';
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

    // Days to go only mean something for the month in progress.
    final isThisMonth = _month.year == now.year && _month.month == now.month;
    final daysLeft = isThisMonth
        ? DateTime(_month.year, _month.month + 1, 0).day - now.day
        : null;

    return AppScaffold(
      padHorizontal: false,
      // Home's moon again, lit by what is left; it follows the limit as it
      // is typed.
      sky: ListenableBuilder(
        listenable: _overallCtrl,
        builder: (context, _) => _BudgetMoon(
            limit: loadFailed ? 0 : _num(_overallCtrl), spent: spent),
      ),
      aurora: ListenableBuilder(
        listenable: _overallCtrl,
        builder: (context, _) {
          final overall = _num(_overallCtrl);
          final hasFigure = overall > 0 && !loadFailed;
          final over = spent >= overall;
          return AuroraPageHeader(
            title: 'Budget',
            room: _BudgetMoon.textRoom,
            subtitle: loadFailed
                ? null
                : '${_money(symbol, spent)} spent, no monthly limit set',
            figureLabel: over ? 'Over budget by' : 'Left to spend',
            figureColor: over ? colors.danger : null,
            figure: hasFigure
                ? _money(symbol, over ? spent - overall : overall - spent)
                : null,
            figureCaption:
                '${_money(symbol, spent)} spent of ${_money(symbol, overall)}'
                '${daysLeft == null ? '' : '\n$daysLeft days to go'}',
            below: _monthPill(context, canNext),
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
          return ListView(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter, 4, AppSpacing.gutter, AppSpacing.xxxl),
            children: [
              if (loadFailed) ...[
                ErrorState(
                  message: budgetState.error!,
                  onRetry: _loadMonth,
                ),
              ] else ...[
                _limitCard(context, ratio, hasLimit: overall > 0),
                const SizedBox(height: 24),
                const SectionHeader(label: 'By category'),
                Text('Leave a limit empty for no limit',
                    style: AppTypography.bodySmall
                        .copyWith(color: colors.textSecondary)),
                const SizedBox(height: 12),
                OpenList(
                  indent: 56,
                  children: [
                    for (final cat in cats)
                      _categoryRow(context, cat,
                          spentByCat[cat['name'] as String] ?? 0, symbol),
                  ],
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

  /// The editable monthly limit with the month's state under its name.
  Widget _limitCard(BuildContext context, double ratio,
      {required bool hasLimit}) {
    final colors = context.colors;
    final (icon, word, ink) = _status(colors, ratio, hasLimit: hasLimit);
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Monthly limit',
            style: AppTypography.labelLarge.copyWith(
                fontWeight: FontWeight.w600, color: colors.textPrimary)),
        const SizedBox(height: 3),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: ink),
          const SizedBox(width: 5),
          Flexible(
            child: Text(hasLimit ? word : 'Set one to track this month',
                style: AppTypography.bodySmall
                    .copyWith(fontWeight: FontWeight.w600, color: ink)),
          ),
        ]),
      ],
    );
    final field =
        _limitField(context, _overallCtrl, 'Monthly limit', width: 132);
    final large = MediaQuery.textScalerOf(context).scale(16) / 16 > 1.3;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                name,
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerRight, child: field),
              ],
            )
          : Row(children: [
              Expanded(child: name),
              const SizedBox(width: 12),
              field,
            ]),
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

  /// Frosted month pill: the month in the middle, arrows either side.
  Widget _monthPill(BuildContext context, bool canNext) {
    final colors = context.colors;
    return Container(
      // No fixed height: the 48dp arrows set it.
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: colors.isDark ? 0.32 : 0.6),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
            color: colors.isDark
                ? Colors.white.withValues(alpha: 0.12)
                : colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _arrow(context, Symbols.chevron_left_rounded, 'Previous month',
              () => _shiftMonth(-1)),
          Flexible(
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
          color: onTap == null ? colors.textDisabled : colors.textPrimary),
    );
  }

  /// One category: icon, name and what is left, a small moon lit by that
  /// share, and the editable limit (on its own line at large text).
  Widget _categoryRow(BuildContext context, Map<String, dynamic> cat,
      double spent, String symbol) {
    final colors = context.colors;
    final name = cat['name'] as String;
    final ctrl = _ctrl(name);
    final limit = _num(ctrl);
    final ratio = limit > 0 ? spent / limit : 0.0;
    final large = MediaQuery.textScalerOf(context).scale(16) / 16 > 1.3;
    final field = [
      if (limit > 0)
        MoonDisc(
            lit: 1 - ratio,
            size: 24,
            tone: ratio >= 0.8 ? budgetColor(colors, ratio) : null),
      const SizedBox(width: 12),
      _limitField(context, ctrl, 'Limit for $name', width: 100),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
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
                    _rowStatus(context, spent, limit, ratio, symbol),
                  ],
                ),
              ),
              if (!large) ...field,
            ],
          ),
          if (large) ...[
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: field),
          ],
        ],
      ),
    );
  }

  /// The line under a category name: what is left, with an icon and a word
  /// once it nears or passes the limit, never colour alone.
  Widget _rowStatus(BuildContext context, double spent, double limit,
      double ratio, String symbol) {
    final colors = context.colors;
    final small = AppTypography.bodySmall.copyWith(
        color: colors.textSecondary, fontFeatures: AppTypography.tabular);
    if (limit <= 0) {
      return Text(
          spent > 0 ? '${_money(symbol, spent)} spent' : 'Nothing spent yet',
          style: small);
    }
    final over = ratio >= 1;
    final left = '${_money(symbol, limit - spent)} left';
    final used = '${_money(symbol, spent)} spent';
    if (ratio < 0.8) return Text('$left\n$used', style: small);
    final (icon, word, ink) = _status(colors, ratio, hasLimit: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: ink),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
                over ? 'Over by ${_money(symbol, spent - limit)}' : word,
                style: small.copyWith(fontWeight: FontWeight.w600, color: ink)),
          ),
        ]),
        Text(over ? used : left, style: small),
      ],
    );
  }
}

/// Home's moon at the top right of the Budget sky, lit by the share left
/// (full without a limit), with that share beside it.
class _BudgetMoon extends StatelessWidget {
  const _BudgetMoon({required this.limit, required this.spent});

  final double limit;
  final double spent;

  /// Share of the width left of the moon, for the header's text.
  static const double textRoom = 0.6;

  @override
  Widget build(BuildContext context) {
    final lit = limit <= 0 ? 1.0 : (1 - spent / limit).clamp(0.0, 1.0);
    final top = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(builder: (context, box) {
      final size = math.min(box.maxWidth * 0.42, 190.0);
      // A quarter of it past the edge.
      final moon =
          Rect.fromLTWH(box.maxWidth - size * 0.76, top + 58, size, size);
      return Stack(
        children: [
          Positioned.fromRect(
              rect: moon, child: MoonDisc(lit: lit, size: size, glow: true)),
          if (limit > 0)
            Positioned.fill(
              child: CustomPaint(
                painter: PhaseLabelPainter(
                  label: spent >= limit
                      ? 'None left'
                      : '${(lit * 100).round()}% left',
                  at: moon.center + Offset(-size * 0.33, -size * 0.37),
                  ink: context.colors.textPrimary,
                  scaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.3),
                ),
              ),
            ),
        ],
      );
    });
  }
}
