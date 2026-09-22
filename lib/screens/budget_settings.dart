import 'package:flutter/material.dart';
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

  TextEditingController _ctrl(String name) => _catCtrls.putIfAbsent(name, () => TextEditingController());

  Future<void> _loadMonth() async {
    final auth = context.read<AuthProvider>();
    final provider = context.read<BudgetProvider>();
    if (auth.userId.isNotEmpty) await provider.fetchBudget(auth.userId, _month);
    if (!mounted) return;
    final budget = provider.budget;
    setState(() {
      _overallCtrl.text = budget != null && budget.overall > 0 ? budget.overall.toStringAsFixed(0) : '';
      for (final c in _catCtrls.values) {
        c.clear();
      }
      for (final e in (budget?.categories ?? const <String, double>{}).entries) {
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
      showTopToast(context, 'Budget saved for ${DateFormat('MMMM').format(_month)}');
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
    final spentByCat = tx.expensesByCategoryForMonth(_month);
    final spent = tx.totalForMonth(_month, 'expense');
    final now = DateTime.now();
    final canNext = _month.isBefore(DateTime(now.year, now.month + 1, 1));

    return AppScaffold(
      topBar: const AppTopBar.standard(title: 'Budget Settings'),
      // Pinned so Save is always reachable without scrolling past nine categories.
      bottomNav: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: AppButton(label: 'Save Budget', loading: _saving, onPressed: _saving ? null : _save),
        ),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([_overallCtrl, ..._catCtrls.values]),
        builder: (context, _) {
          final overall = _num(_overallCtrl);
          final ratio = overall > 0 ? spent / overall : 0.0;
          final catSum = _catCtrls.values.fold<double>(0, (s, c) => s + _num(c));
          return ListView(
            padding: const EdgeInsets.only(top: 6, bottom: AppSpacing.xxxl),
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Previous month',
                        onPressed: () => _shiftMonth(-1),
                        icon: Icon(Symbols.chevron_left_rounded, size: 19, color: colors.textSecondary),
                      ),
                      Text(DateFormat('MMMM yyyy').format(_month),
                          style: AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w700, color: colors.textPrimary)),
                      IconButton(
                        tooltip: 'Next month',
                        onPressed: canNext ? () => _shiftMonth(1) : null,
                        icon: Icon(Symbols.chevron_right_rounded, size: 19, color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('MONTHLY LIMIT', style: AppTypography.labelSmall.copyWith(color: colors.textSecondary)),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: colors.primary, width: 1.5))),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(symbol, style: AppTypography.labelLarge.copyWith(fontSize: 18, color: colors.textSecondary)),
                          const SizedBox(width: 5),
                          Expanded(
                            child: TextField(
                              controller: _overallCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                              style: AppTypography.headlineMoney.copyWith(
                                fontSize: 30,
                                letterSpacing: -0.8,
                                color: colors.textPrimary,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                              decoration: InputDecoration(
                                hintText: 'No limit',
                                hintStyle: AppTypography.headlineMoney.copyWith(fontSize: 30, letterSpacing: -0.8, color: colors.textSecondary),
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
                    ),
                    if (overall > 0) ...[
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${AppMoneyFormat.currency(symbol, spent)} spent',
                              style: AppTypography.labelMedium.copyWith(fontSize: 12, color: colors.textSecondary)),
                          Text(
                            ratio >= 1 ? 'Over budget' : '${(ratio * 100).round()}% used',
                            style: AppTypography.labelMedium.copyWith(
                              fontSize: 12,
                              color: ratio >= 1 ? colors.danger : (ratio >= 0.8 ? colors.warningInk : colors.textSecondary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      AppProgressBar(value: ratio, color: budgetColor(colors, ratio), height: 10),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('CATEGORY LIMITS', style: AppTypography.labelSmall.copyWith(color: colors.textSecondary)),
                  Text('Leave empty for no limit',
                      style: AppTypography.bodySmall.copyWith(fontSize: 12, color: colors.textSecondary)),
                ],
              ),
              const SizedBox(height: 12),
              // One card with hairline dividers instead of nine separate boxes.
              AppCard(
                radius: 20,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    for (var i = 0; i < cats.length; i++) ...[
                      if (i > 0) Divider(height: 1, thickness: 1, color: colors.border),
                      _categoryRow(context, cats[i], spentByCat[cats[i]['name'] as String] ?? 0, symbol),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (overall > 0 && catSum > overall) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(color: colors.warningTint, borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Symbols.info_rounded, size: 20, color: colors.warningInk),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Category limits add up to ${AppMoneyFormat.currency(symbol, catSum)}, which is more than your monthly limit.',
                          style: AppTypography.labelMedium.copyWith(fontSize: 12, fontWeight: FontWeight.w500, color: colors.warningInk),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _categoryRow(BuildContext context, Map<String, dynamic> cat, double spent, String symbol) {
    final colors = context.colors;
    final name = cat['name'] as String;
    final ctrl = _ctrl(name);
    final limit = _num(ctrl);
    final ratio = limit > 0 ? spent / limit : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        children: [
          Row(
            children: [
              CategoryIcon(icon: getCategoryIcon(cat['icon'] as String), color: Color(cat['color'] as int)),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: AppTypography.labelMedium.copyWith(fontSize: 14, color: colors.textPrimary)),
                    Text(
                      spent > 0 ? '${AppMoneyFormat.currency(symbol, spent)} spent' : 'No spending yet',
                      style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 108,
                child: TextField(
                  controller: ctrl,
                  textAlign: TextAlign.right,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                  style: AppTypography.labelMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration(
                    hintText: 'No limit',
                    hintStyle: AppTypography.labelMedium.copyWith(fontWeight: FontWeight.w700, color: colors.textSecondary),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 13),
                    filled: false,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: colors.borderStrong)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: colors.borderStrong)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: colors.primary, width: 1.5)),
                  ),
                ),
              ),
            ],
          ),
          if (limit > 0) ...[
            const SizedBox(height: 10),
            AppProgressBar(value: ratio, color: budgetColor(colors, ratio), height: 6),
          ],
        ],
      ),
    );
  }
}
