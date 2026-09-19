import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/auth_provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/transaction_grouping.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/skeleton_loader.dart';
import '../widgets/inputs/search_field.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/stat_card.dart';
import '../widgets/transactions/transaction_grouped_sliver.dart';
import 'edit_transaction.dart';

class TransactionTypeListScreen extends StatefulWidget {
  const TransactionTypeListScreen({super.key, required this.type});

  final String type;

  @override
  State<TransactionTypeListScreen> createState() => _TransactionTypeListScreenState();
}

class _TransactionTypeListScreenState extends State<TransactionTypeListScreen> {
  final _search = TextEditingController();
  String _query = '';
  final Set<String> _selectedIds = {};

  bool get _isIncome => widget.type == 'income';
  bool get _selectionActive => _selectedIds.isNotEmpty;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _exitSelection() => setState(_selectedIds.clear);

  List<TransactionModel> _filtered(TransactionProvider p) {
    var list = List<TransactionModel>.from(_isIncome ? p.incomeList : p.expenses);
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list
          .where((t) =>
              t.title.toLowerCase().contains(q) ||
              t.category.toLowerCase().contains(q) ||
              t.notes.toLowerCase().contains(q))
          .toList();
    }
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  void _toggle(TransactionModel tx) => setState(() {
        if (!_selectedIds.add(tx.id)) _selectedIds.remove(tx.id);
      });

  Future<void> _deleteSelected(TransactionProvider txProvider) async {
    final n = _selectedIds.length;
    if (n == 0) return;
    final ok = await showConfirmDialog(
      context,
      title: _isIncome ? 'Delete income' : 'Delete expenses',
      message: n == 1
          ? (_isIncome ? 'Delete this income entry?' : 'Delete this expense?')
          : (_isIncome ? 'Delete $n income entries?' : 'Delete $n expenses?'),
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final success = await txProvider.deleteTransactions(_selectedIds.toList());
    if (!mounted) return;
    setState(_selectedIds.clear);
    if (success) {
      showTopToast(context, n == 1 ? '1 entry deleted' : '$n entries deleted');
    } else if (txProvider.error != null) {
      showTopToast(context, txProvider.error!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final txProvider = Provider.of<TransactionProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final customCats = Provider.of<CategoryProvider>(context).customCategories;
    final filtered = _filtered(txProvider);
    final month = DateFormat('MMMM yyyy').format(txProvider.selectedMonth).toUpperCase();
    final total = _isIncome ? txProvider.totalIncome : txProvider.totalExpenses;
    final loading = txProvider.isLoading && txProvider.transactions.isEmpty;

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
                onSelectAll: () => setState(() => _selectedIds.addAll(filtered.map((t) => t.id))),
                onDelete: () => _deleteSelected(txProvider),
              )
            : AppTopBar.standard(title: _isIncome ? 'Income' : 'Expenses'),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: StatCard(
                    icon: _isIncome ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                    label: _isIncome ? '$month INCOME' : '$month EXPENSES',
                    amount: total,
                    type: _isIncome ? MoneyType.income : MoneyType.expense,
                    currencySymbol: auth.currencySymbol,
                    trendText: '${filtered.length} transaction${filtered.length == 1 ? '' : 's'}',
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: SearchField(
                    controller: _search,
                    hint: _isIncome ? 'Search income' : 'Search expenses',
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
              ),
              if (loading)
                SliverList.builder(itemCount: 6, itemBuilder: (_, __) => const SkeletonListTile())
              else if (filtered.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: _query.isNotEmpty
                        ? EmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'No matches for "$_query"',
                            actionLabel: 'Clear search',
                            onAction: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          )
                        : EmptyState(
                            icon: Icons.receipt_long_outlined,
                            title: _isIncome ? 'No income recorded' : 'No expenses recorded',
                            subtitle: _isIncome
                                ? 'Add your first income to get started'
                                : 'Add your first expense to get started',
                            actionLabel: _isIncome ? 'Add Income' : 'Add Expense',
                            onAction: () => Navigator.pushNamed(context, _isIncome ? '/add_income' : '/add_expense'),
                          ),
                  ),
                )
              else
                TransactionGroupedSliver(
                  groups: groupByDay(filtered),
                  currencySymbol: auth.currencySymbol,
                  customCategories: customCats,
                  selectedIds: _selectedIds,
                  selectionMode: _selectionActive,
                  useRelativeDayLabels: txProvider.isViewingCurrentMonth,
                  onTap: (tx) => _selectionActive
                      ? _toggle(tx)
                      : Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => EditTransactionScreen(transaction: tx)),
                        ),
                  onLongPress: (tx) => setState(() => _selectedIds.add(tx.id)),
                  onSwipeDelete: (tx) {
                    txProvider.deleteTransaction(tx.id);
                    showTopToast(context, '${tx.title} deleted');
                  },
                ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.huge)),
            ],
          ),
        ),
      ),
    );
  }
}
