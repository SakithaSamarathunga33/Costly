import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/profile_provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../widgets/charts/month_bars.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/skeleton_loader.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/money_text.dart';
import '../widgets/app_animations.dart';
import '../widgets/money/transaction_tile.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Income / Expenses list: back bar, monthly total + 6-month bars, card rows.
class TransactionTypeListScreen extends StatefulWidget {
  const TransactionTypeListScreen({super.key, required this.type});

  final String type;

  @override
  State<TransactionTypeListScreen> createState() =>
      _TransactionTypeListScreenState();
}

class _TransactionTypeListScreenState extends State<TransactionTypeListScreen> {
  final Set<String> _selectedIds = {};

  bool get _isIncome => widget.type == 'income';
  bool get _selectionActive => _selectedIds.isNotEmpty;

  // Sorted copy of the month's rows, rebuilt only when the provider changes.
  int _listVersion = -1;
  List<TransactionModel> _list = const [];

  List<TransactionModel> _sorted(TransactionProvider p) {
    if (_listVersion != p.version) {
      _listVersion = p.version;
      _list = List<TransactionModel>.from(_isIncome ? p.incomeList : p.expenses)
        ..sort((a, b) => b.date.compareTo(a.date));
    }
    return _list;
  }

  void _exitSelection() => setState(_selectedIds.clear);

  void _toggle(TransactionModel tx) => setState(() {
        if (!_selectedIds.add(tx.id)) _selectedIds.remove(tx.id);
      });

  Future<void> _deleteSelected(
      TransactionProvider txProvider, List<TransactionModel> all) async {
    final n = _selectedIds.length;
    final ok = await showConfirmDialog(
      context,
      title: n == 1 ? 'Delete this transaction?' : 'Delete $n transactions?',
      message:
          "This can't be undone, but we'll give you a chance to undo right after.",
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final removed = all.where((t) => _selectedIds.contains(t.id)).toList();
    final success = await txProvider.deleteTransactions(_selectedIds.toList());
    if (!mounted) return;
    setState(_selectedIds.clear);
    if (success) {
      showTopToast(
        context,
        '$n transaction${n == 1 ? '' : 's'} deleted',
        onUndo: () => txProvider.restoreTransactions(removed),
      );
    } else if (txProvider.error != null) {
      showTopToast(context, txProvider.error!, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final txProvider = Provider.of<TransactionProvider>(context);
    final symbol =
        context.select<ProfileProvider, String>((a) => a.currencySymbol);
    final customCats = Provider.of<CategoryProvider>(context).customCategories;
    final list = _sorted(txProvider);
    final total = _isIncome ? txProvider.totalIncome : txProvider.totalExpenses;
    final typeColor = _isIncome ? colors.income : colors.expense;
    final loading = txProvider.isLoading && txProvider.transactions.isEmpty;
    final title = _isIncome ? 'Income' : 'Expenses';
    final now = DateTime.now();

    String subtitle(TransactionModel t) {
      final d = DateTime(t.date.year, t.date.month, t.date.day);
      final today = DateTime(now.year, now.month, now.day);
      final recent = d == today || d == today.subtract(const Duration(days: 1));
      final months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ];
      final h = t.date.hour % 12 == 0 ? 12 : t.date.hour % 12;
      final time =
          '$h:${t.date.minute.toString().padLeft(2, '0')} ${t.date.hour < 12 ? 'AM' : 'PM'}';
      return '${t.category} · ${recent ? time : '${t.date.day} ${months[t.date.month - 1]}'}';
    }

    return PopScope(
      canPop: !_selectionActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectionActive) _exitSelection();
      },
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: _selectionActive
            ? AppTopBar.selection(
                count: _selectedIds.length,
                onClose: _exitSelection,
                onSelectAll: () =>
                    setState(() => _selectedIds.addAll(list.map((t) => t.id))),
                onDelete: () => _deleteSelected(txProvider, list),
              )
            : AppTopBar.standard(
                title: title,
                subtitle: _isIncome
                    ? 'All income this month'
                    : 'All expenses this month'),
        body: Builder(builder: (context) {
          // Header card + spacer, then either skeletons, the empty state or
          // one tile per row, built lazily as they scroll in.
          final rows = loading ? 5 : (list.isEmpty ? 1 : list.length);
          Widget item(int i) {
            if (i == 0) {
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                      colors.primary
                          .withValues(alpha: colors.isDark ? 0.12 : 0.06),
                      colors.surface),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: colors.border),
                  boxShadow: AppShadows.card(colors),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: typeColor.withValues(
                                alpha: colors.isDark ? 0.18 : 0.12),
                          ),
                          child: Icon(
                              _isIncome
                                  ? Symbols.arrow_upward_rounded
                                  : Symbols.arrow_downward_rounded,
                              size: 20,
                              color: typeColor),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${title.toUpperCase()} THIS MONTH',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelSmall.copyWith(
                                      letterSpacing: 1.2,
                                      color: colors.textSecondary)),
                              const SizedBox(height: 2),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '${_isIncome ? '+ ' : '− '}${AppMoneyFormat.currency(symbol, total)}',
                                  style: AppTypography.moneyStyle(
                                          MoneySize.headline)
                                      .copyWith(
                                          color: _isIncome
                                              ? colors.income
                                              : colors.expense),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 78,
                      child: MonthBars(
                        values: _isIncome
                            ? txProvider.rollingSixMonthIncomeTotals
                            : txProvider.rollingSixMonthExpenseTotals,
                        labels: txProvider.rollingSixMonthLabels,
                        color: typeColor,
                      ),
                    ),
                  ],
                ),
              );
            }
            if (i == 1) return const SizedBox(height: 16);
            final r = i - 2;
            if (loading) return const SkeletonListTile();
            if (list.isEmpty) {
              return EmptyState(
                icon: Symbols.add_rounded,
                title:
                    _isIncome ? 'No income recorded.' : 'No expenses recorded.',
                subtitle: _isIncome
                    ? 'Add your first income\nto get started.'
                    : 'Add your first expense\nto get started.',
                actionLabel: _isIncome ? 'Add income' : 'Add expense',
                onAction: () => Navigator.pushNamed(
                    context, _isIncome ? '/add_income' : '/add_expense'),
              );
            }
            final tx = list[r];
            final tile = TransactionTile(
              card: true,
              radius: AppRadius.lg,
              title: tx.title,
              subtitle: subtitle(tx),
              amount: tx.amount,
              type: _isIncome ? MoneyType.income : MoneyType.expense,
              icon: getCategoryIconByName(tx.category, customCats),
              iconColor: getCategoryColor(tx.category, customCats),
              currencySymbol: symbol,
              tags: tx.tags,
              selected: _selectedIds.contains(tx.id),
              selectionMode: _selectionActive,
              onTap: () => _selectionActive
                  ? _toggle(tx)
                  : Navigator.pushNamed(context, '/edit_transaction',
                      arguments: tx),
              onLongPress: () => setState(() => _selectedIds.add(tx.id)),
              // Screen-reader equivalents of long press / bulk delete.
              onSelect: () => setState(() => _selectedIds.add(tx.id)),
              onDelete: () {
                setState(() => _selectedIds
                  ..clear()
                  ..add(tx.id));
                unawaited(_deleteSelected(txProvider, list));
              },
            );
            return Padding(
                padding: const EdgeInsets.only(bottom: 8), child: tile);
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter, 6, AppSpacing.gutter, AppSpacing.huge),
            itemCount: rows + 2,
            itemBuilder: (_, i) => i < 6
                ? FadeSlideIn(
                    delay: Duration(milliseconds: i * 28), child: item(i))
                : item(i),
          );
        }),
      ),
    );
  }
}
