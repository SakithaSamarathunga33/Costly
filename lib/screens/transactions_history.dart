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
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/money/money_text.dart';
import '../widgets/root_back_handler.dart';
import '../widgets/transactions/transaction_grouped_sliver.dart';
import 'edit_transaction.dart';

class TransactionsHistoryScreen extends StatefulWidget {
  const TransactionsHistoryScreen({super.key});

  @override
  State<TransactionsHistoryScreen> createState() => _TransactionsHistoryScreenState();
}

class _TransactionsHistoryScreenState extends State<TransactionsHistoryScreen> {
  // 0 = All, 1 = Income, 2 = Expenses
  int _filterIndex = 0;
  String _query = '';
  String? _categoryFilter;
  String? _tagFilter;
  DateTimeRange? _range;
  bool _selecting = false;
  final Set<String> _selectedIds = {};
  final _search = TextEditingController();

  bool get _selectionActive => _selecting || _selectedIds.isNotEmpty;
  bool get _hasFilters =>
      _query.isNotEmpty ||
      _categoryFilter != null ||
      _tagFilter != null ||
      _range != null ||
      _filterIndex != 0;

  void _exitSelection() => setState(() {
        _selecting = false;
        _selectedIds.clear();
      });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String && _categoryFilter == null) {
      _categoryFilter = args;
    } else if (args is Map<String, dynamic> && _filterIndex == 0) {
      final type = args['type'] as String?;
      if (type == 'income') _filterIndex = 1;
      if (type == 'expense') _filterIndex = 2;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<TransactionModel> _filtered(TransactionProvider p) {
    var list = switch (_filterIndex) {
      1 => p.incomeList,
      2 => p.expenses,
      _ => p.transactions,
    };
    if (_range != null) {
      final start = DateUtils.dateOnly(_range!.start);
      final end = DateUtils.dateOnly(_range!.end).add(const Duration(days: 1));
      list = list.where((t) => !t.date.isBefore(start) && t.date.isBefore(end)).toList();
    }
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
      _range = null;
      _filterIndex = 0;
    });
  }

  Future<void> _pickCategory(TransactionProvider p, List<Map<String, dynamic>> customCats) async {
    final cats = <String>{for (final t in p.transactions) t.category}.toList()..sort();
    final picked = await showAppBottomSheet<String>(
      context,
      title: 'Category',
      child: Builder(builder: (ctx) {
        final colors = ctx.colors;
        Widget row(String? name) {
          final color = name == null ? colors.primary : getCategoryColor(name, customCats);
          return InkWell(
            onTap: () => Navigator.pop(ctx, name ?? ''),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  CategoryIcon(
                    icon: name == null ? Icons.apps_rounded : getCategoryIconByName(name, customCats),
                    color: color,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      name ?? 'All categories',
                      style: AppTypography.labelLarge.copyWith(color: colors.textPrimary),
                    ),
                  ),
                  if (name == _categoryFilter) Icon(Icons.check_rounded, color: colors.primary),
                ],
              ),
            ),
          );
        }

        return Column(children: [row(null), for (final c in cats) row(c)]);
      }),
    );
    if (picked == null || !mounted) return;
    setState(() => _categoryFilter = picked.isEmpty ? null : picked);
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _range,
    );
    if (picked != null && mounted) setState(() => _range = picked);
  }

  Future<void> _deleteSelected(TransactionProvider p) async {
    final n = _selectedIds.length;
    if (n == 0) {
      showTopToast(context, 'Select a transaction first', kind: ToastKind.info);
      return;
    }
    final ok = await showConfirmDialog(
      context,
      title: n == 1 ? 'Delete this transaction?' : 'Delete $n transactions?',
      message: "This can't be undone.",
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final success = await p.deleteTransactions(_selectedIds.toList());
    if (!mounted) return;
    _exitSelection();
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
              : AppTopBar.large(
                  title: 'History',
                  actions: [
                    TextButton(
                      onPressed: () => setState(() => _selecting = true),
                      child: Text(
                        'Select',
                        style: AppTypography.labelMedium
                            .copyWith(color: colors.primary, fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
          body: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: CustomScrollView(
                  slivers: [
                    if (!_selectionActive) ...[
                      const SliverToBoxAdapter(child: SizedBox(height: 4)),
                      SliverToBoxAdapter(
                        child: SearchField(
                          controller: _search,
                          hint: 'Search title, category, notes',
                          onChanged: (v) => setState(() => _query = v),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: FilterChipRow(
                          labels: const ['All', 'Income', 'Expenses'],
                          selectedIndex: _filterIndex,
                          onSelected: (i) => setState(() => _filterIndex = i),
                          trailing: [
                            FilterDropdownChip(
                              label: _categoryFilter ?? 'Category',
                              active: _categoryFilter != null,
                              onTap: () => _pickCategory(txProvider, customCats),
                            ),
                            FilterDropdownChip(
                              label: _range == null
                                  ? 'Date range'
                                  : '${DateFormat('d MMM').format(_range!.start)} – ${DateFormat('d MMM').format(_range!.end)}',
                              active: _range != null,
                              onTap: _pickRange,
                            ),
                          ],
                        ),
                      ),
                      if (_tagFilter != null)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: ActiveFilterBanner(
                              label: 'Filtered by #$_tagFilter',
                              onClear: () => setState(() => _tagFilter = null),
                            ),
                          ),
                        ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text.rich(
                            TextSpan(
                              style: AppTypography.labelMedium.copyWith(
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                              children: [
                                TextSpan(
                                  text: 'In +${AppMoneyFormat.currency(symbol, totalIn)}',
                                  style: TextStyle(color: colors.income),
                                ),
                                TextSpan(text: '  ·  ', style: TextStyle(color: colors.textDisabled)),
                                TextSpan(
                                  text: 'Out −${AppMoneyFormat.currency(symbol, totalOut)}',
                                  style: TextStyle(color: colors.expense),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (loading)
                      SliverList.builder(itemCount: 6, itemBuilder: (_, __) => const SkeletonListTile())
                    else if (filtered.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: _hasFilters
                              ? EmptyState(
                                  icon: Icons.search_off_rounded,
                                  title: 'No matches',
                                  subtitle: 'Nothing matches the filters you have on right now.',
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
                                _selecting = true;
                                if (!_selectedIds.add(tx.id)) _selectedIds.remove(tx.id);
                              })
                            : Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => EditTransactionScreen(transaction: tx)),
                              ),
                        onLongPress: (tx) => setState(() {
                          _selecting = true;
                          _selectedIds.add(tx.id);
                        }),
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
