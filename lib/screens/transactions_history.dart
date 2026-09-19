import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/auth_provider.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/top_toast.dart';
import '../utils/transaction_grouping.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/skeleton_loader.dart';
import '../widgets/floating_nav_bar.dart';
import '../widgets/inputs/active_filter_banner.dart';
import '../widgets/inputs/filter_chip_row.dart';
import '../widgets/inputs/search_field.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/stat_card.dart';
import '../widgets/root_back_handler.dart';
import '../widgets/transactions/transaction_grouped_sliver.dart';
import 'edit_transaction.dart';

class TransactionsHistoryScreen extends StatefulWidget {
  const TransactionsHistoryScreen({super.key});

  @override
  State<TransactionsHistoryScreen> createState() => _TransactionsHistoryScreenState();
}

class _TransactionsHistoryScreenState extends State<TransactionsHistoryScreen> {
  int _filterIndex = 0;
  String _query = '';
  String? _categoryFilter;
  String? _tagFilter;
  final Set<String> _selectedIds = {};
  final _search = TextEditingController();

  bool get _selectionActive => _selectedIds.isNotEmpty;
  bool get _hasFilters => _query.isNotEmpty || _categoryFilter != null || _tagFilter != null || _filterIndex != 0;

  void _exitSelection() => setState(_selectedIds.clear);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String && _categoryFilter == null) {
      _categoryFilter = args;
    } else if (args is Map<String, dynamic> && _filterIndex == 0) {
      final type = args['type'] as String?;
      if (type == 'income') _filterIndex = 2;
      if (type == 'expense') _filterIndex = 1;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<TransactionModel> _filtered(TransactionProvider p) {
    var list = switch (_filterIndex) {
      1 => p.expenses,
      2 => p.incomeList,
      _ => p.transactions,
    };
    if (_categoryFilter != null) list = list.where((t) => t.category == _categoryFilter).toList();
    if (_tagFilter != null) list = list.where((t) => t.tags.contains(_tagFilter)).toList();
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      list = list
          .where((t) =>
              t.title.toLowerCase().contains(q) ||
              t.category.toLowerCase().contains(q) ||
              t.notes.toLowerCase().contains(q))
          .toList();
    }
    return List<TransactionModel>.from(list)..sort((a, b) => b.date.compareTo(a.date));
  }

  void _clearFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _categoryFilter = null;
      _tagFilter = null;
      _filterIndex = 0;
    });
  }

  Future<void> _deleteSelected(TransactionProvider p) async {
    final n = _selectedIds.length;
    if (n == 0) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Delete transactions',
      message: n == 1 ? 'Delete this transaction?' : 'Delete $n transactions?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final success = await p.deleteTransactions(_selectedIds.toList());
    if (!mounted) return;
    setState(_selectedIds.clear);
    showTopToast(
      context,
      success ? '$n transaction${n == 1 ? '' : 's'} deleted' : (p.error ?? 'Failed to delete transactions'),
      isError: !success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final txProvider = Provider.of<TransactionProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    final customCats = Provider.of<CategoryProvider>(context).customCategories;
    final filtered = _filtered(txProvider);
    final symbol = auth.currencySymbol;
    final totalIn = filtered.where((t) => t.type == 'income').fold(0.0, (s, t) => s + t.amount);
    final totalOut = filtered.where((t) => t.type == 'expense').fold(0.0, (s, t) => s + t.amount);
    final loading = txProvider.isLoading && txProvider.transactions.isEmpty;

    return PopScope(
      canPop: !_selectionActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectionActive) _exitSelection();
      },
      child: RootBackHandler(
        child: Scaffold(
          backgroundColor: colors.background,
          appBar: _selectionActive
              ? AppTopBar.selection(
                  count: _selectedIds.length,
                  onClose: _exitSelection,
                  onSelectAll: () => setState(() => _selectedIds.addAll(filtered.map((t) => t.id))),
                  onDelete: () => _deleteSelected(txProvider),
                )
              : const AppTopBar.large(title: 'History'),
          body: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Text(
                        DateFormat('MMMM yyyy').format(txProvider.selectedMonth),
                        style: AppTypography.labelMedium.copyWith(color: colors.textSecondary),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                        child: Row(
                          children: [
                            Expanded(
                              child: StatCard(
                                icon: Icons.arrow_downward_rounded,
                                label: 'IN',
                                amount: totalIn,
                                type: MoneyType.income,
                                currencySymbol: symbol,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: StatCard(
                                icon: Icons.arrow_upward_rounded,
                                label: 'OUT',
                                amount: totalOut,
                                type: MoneyType.expense,
                                currencySymbol: symbol,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SearchField(
                        controller: _search,
                        hint: 'Search transactions',
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: FilterChipRow(
                        labels: const ['All', 'Expenses', 'Income'],
                        selectedIndex: _filterIndex,
                        onSelected: (i) => setState(() => _filterIndex = i),
                      ),
                    ),
                    if (_categoryFilter != null)
                      SliverToBoxAdapter(
                        child: ActiveFilterBanner(
                          label: _categoryFilter!,
                          icon: getCategoryIconByName(_categoryFilter!, customCats),
                          color: getCategoryColor(_categoryFilter!, customCats),
                          onClear: () => setState(() => _categoryFilter = null),
                        ),
                      ),
                    if (_tagFilter != null)
                      SliverToBoxAdapter(
                        child: ActiveFilterBanner(
                          label: '#$_tagFilter',
                          onClear: () => setState(() => _tagFilter = null),
                        ),
                      ),
                    if (loading)
                      SliverList.builder(itemCount: 6, itemBuilder: (_, __) => const SkeletonListTile())
                    else if (filtered.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: _hasFilters
                              ? EmptyState(
                                  icon: Icons.search_off_rounded,
                                  title: 'No matches found',
                                  subtitle: 'Try changing your search or filters',
                                  actionLabel: 'Clear filters',
                                  onAction: _clearFilters,
                                )
                              : EmptyState(
                                  icon: Icons.receipt_long_outlined,
                                  title: 'No transactions yet',
                                  subtitle: 'Add your first expense to get started',
                                  actionLabel: 'Add Expense',
                                  onAction: () => Navigator.pushNamed(context, '/add_expense'),
                                ),
                        ),
                      )
                    else
                      TransactionGroupedSliver(
                        groups: groupByDay(filtered),
                        currencySymbol: symbol,
                        customCategories: customCats,
                        selectedIds: _selectedIds,
                        selectionMode: _selectionActive,
                        useRelativeDayLabels: txProvider.isViewingCurrentMonth,
                        onTap: (tx) => _selectionActive
                            ? setState(() {
                                if (!_selectedIds.add(tx.id)) _selectedIds.remove(tx.id);
                              })
                            : Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => EditTransactionScreen(transaction: tx)),
                              ),
                        onLongPress: (tx) => setState(() => _selectedIds.add(tx.id)),
                        onSwipeDelete: (tx) {
                          txProvider.deleteTransaction(tx.id);
                          showTopToast(context, '${tx.title} deleted');
                        },
                        onTagTap: (tag) => setState(() => _tagFilter = _tagFilter == tag ? null : tag),
                      ),
                    const SliverToBoxAdapter(child: SizedBox(height: kFloatingNavBarClearance)),
                  ],
                ),
              ),
              const FloatingNavBar(currentIndex: 1),
            ],
          ),
        ),
      ),
    );
  }
}
