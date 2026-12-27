import '../widgets/feedback/tappable.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/profile_provider.dart';
import '../providers/category_provider.dart';
import '../providers/wallet_provider.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/top_toast.dart';
import '../utils/transaction_filters.dart';
import '../utils/transaction_search.dart';
import '../utils/transaction_grouping.dart';
import '../widgets/app_animations.dart';
import '../widgets/feedback/app_fab.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../widgets/feedback/empty_state.dart';
import '../widgets/feedback/load_error_state.dart';
import '../widgets/feedback/skeleton_loader.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/inputs/active_filter_banner.dart';
import '../widgets/inputs/menu_choice.dart';
import '../widgets/inputs/search_field.dart';
import '../widgets/inputs/segmented_toggle.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/layout/aurora_backdrop.dart';
import '../widgets/money/glass_stat_chip.dart';
import '../widgets/money/money_text.dart';
import '../widgets/inputs/wallet_picker.dart';
import '../widgets/transactions/transaction_filter_sheet.dart';
import '../widgets/transactions/transaction_grouped_sliver.dart';
import '../widgets/transactions/split_delete_dialog.dart';
import 'main_shell.dart';

/// Recent search terms for the session.
// ponytail: in-memory only; persist to SharedPreferences if people ask for it
// to survive restarts.
final List<String> _recentSearches = [];

class TransactionsHistoryScreen extends StatefulWidget {
  const TransactionsHistoryScreen({super.key});

  /// Set by Home's search button; the screen opens its search bar on first
  /// build or live, then clears it.
  static final searchRequested = ValueNotifier<bool>(false);

  @override
  State<TransactionsHistoryScreen> createState() =>
      _TransactionsHistoryScreenState();
}

class _TransactionsHistoryScreenState extends State<TransactionsHistoryScreen> {
  TransactionFilters _filters = const TransactionFilters();
  String _query = '';
  String? _tagFilter;
  bool _searching = false;
  bool _selecting = false;
  final Set<String> _selectedIds = {};
  final _search = TextEditingController();

  bool get _selectionActive => _selecting || _selectedIds.isNotEmpty;
  bool get _hasFilters =>
      _query.isNotEmpty || _tagFilter != null || _filters.isActive;

  void _exitSelection() => setState(() {
        _selecting = false;
        _selectedIds.clear();
      });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is String && _filters.categories.isEmpty) {
      _filters = _filters.copyWith(categories: {args});
    } else if (args is Map<String, dynamic> && _filters.typeIndex == 0) {
      final type = args['type'] as String?;
      if (type == 'income') _filters = _filters.copyWith(typeIndex: 1);
      if (type == 'expense') _filters = _filters.copyWith(typeIndex: 2);
    }
  }

  @override
  void initState() {
    super.initState();
    TransactionsHistoryScreen.searchRequested.addListener(_openSearch);
    // setState is not allowed yet, so a request made before this tab was
    // built is taken directly.
    if (TransactionsHistoryScreen.searchRequested.value) {
      TransactionsHistoryScreen.searchRequested.value = false;
      _searching = true;
    }
  }

  void _openSearch() {
    if (!TransactionsHistoryScreen.searchRequested.value) return;
    TransactionsHistoryScreen.searchRequested.value = false;
    if (mounted) setState(() => _searching = true);
  }

  @override
  void dispose() {
    TransactionsHistoryScreen.searchRequested.removeListener(_openSearch);
    _search.dispose();
    super.dispose();
  }

  // Memo of the filtered list and its day groups: rebuilt only when the data
  // (provider version), the filters, the tag, the query or the default wallet
  // change, not on every unrelated rebuild (selection toggles, search focus).
  int _memoVersion = -1;
  TransactionFilters? _memoFilters;
  String? _memoTag;
  String _memoQuery = '';
  String _memoWallet = '';
  List<TransactionModel> _memoList = const [];
  List<DayGroup> _memoGroups = const [];

  /// Income and expense totals for the hero's chips: every filter but the
  /// type, so picking Income or Transfers never zeroes the other figure.
  ({double income, double expense}) _memoTotals = (income: 0, expense: 0);

  List<TransactionModel> _filtered(TransactionProvider p) {
    final wallets = context.read<WalletProvider>();
    final defaultId = wallets.wallets.isEmpty ? '' : wallets.defaultWallet.id;
    if (_memoVersion == p.version &&
        identical(_memoFilters, _filters) &&
        _memoTag == _tagFilter &&
        _memoQuery == _query &&
        _memoWallet == defaultId) {
      return _memoList;
    }
    _memoVersion = p.version;
    _memoFilters = _filters;
    _memoTag = _tagFilter;
    _memoQuery = _query;
    _memoWallet = defaultId;
    _memoList = _computeFiltered(p, _filters, defaultId);
    _memoGroups = groupByDay(_memoList);
    final all = _filters.typeIndex == 0
        ? _memoList
        : _computeFiltered(p, _filters.copyWith(typeIndex: 0), defaultId);
    var income = 0.0, expense = 0.0;
    for (final t in all) {
      if (t.type == 'income') income += t.amount;
      if (t.type == 'expense') expense += t.amount;
    }
    _memoTotals = (income: income, expense: expense);
    return _memoList;
  }

  List<TransactionModel> _computeFiltered(
      TransactionProvider p, TransactionFilters filters, String defaultId) {
    var list = applyTransactionFilters(
      p.transactions,
      filters,
      defaultWalletId: defaultId,
    );
    if (_tagFilter != null) {
      list = list.where((t) => t.tags.contains(_tagFilter)).toList();
    }
    if (_query.isNotEmpty) {
      list = list.where((t) => matchesQuery(t, _query)).toList();
    }
    return List<TransactionModel>.from(list)
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  /// Rows each in-flight swipe will delete (the part, or the whole bill),
  /// keyed by the swiped row so overlapping swipes cannot mix them up.
  final _swipeRows = <String, List<TransactionModel>>{};

  /// Asked before a swiped row leaves: a split part offers "this part" or
  /// "whole bill". Cancel keeps the row.
  Future<bool> _confirmSwipe(
      TransactionModel tx, TransactionProvider txProvider) async {
    _swipeRows[tx.id] = [tx];
    if (tx.splitId == null) return true;
    final parts = txProvider.splitParts(tx.splitId!);
    if (parts.length < 2) return true;
    final choice = await showSplitDeleteChoice(context, parts: parts.length);
    if (choice == null) return false;
    if (choice == SplitDeleteChoice.bill) _swipeRows[tx.id] = parts;
    return true;
  }

  void _deleteSwiped(TransactionModel tx, TransactionProvider txProvider) {
    final rows = _swipeRows.remove(tx.id) ?? [tx];
    txProvider.deleteTransactions(rows.map((t) => t.id).toList());
    showTopToast(
      context,
      rows.length > 1 ? 'Split bill deleted' : '${tx.title} deleted',
      onUndo: () => txProvider.restoreTransactions(rows),
    );
  }

  void _clearFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _tagFilter = null;
      _filters = const TransactionFilters();
    });
  }

  void _rememberSearch(String q) {
    final term = q.trim();
    if (term.isEmpty) return;
    _recentSearches.remove(term);
    _recentSearches.insert(0, term);
    if (_recentSearches.length > 6) _recentSearches.removeLast();
  }

  Future<void> _openFilters(TransactionProvider p) async {
    final cats = <String>{for (final t in p.transactions) t.category}.toList()
      ..sort();
    final maxAmount = p.transactions.isEmpty
        ? 100000.0
        : p.transactions.map((t) => t.amount).reduce((a, b) => a > b ? a : b);
    final result = await showTransactionFilterSheet(
      context,
      initial: _filters,
      categories: cats,
      amountCeiling: maxAmount,
      currencySymbol:
          Provider.of<ProfileProvider>(context, listen: false).currencySymbol,
      wallets: [
        for (final w in context.read<WalletProvider>().wallets)
          WalletOption(
              id: w.id,
              name: w.name,
              iconKey: w.icon,
              colorValue: w.color,
              bank: w.bank),
      ],
    );
    if (result != null && mounted) setState(() => _filters = result);
  }

  Future<void> _deleteSelected(TransactionProvider p) async {
    final n = _selectedIds.length;
    if (n == 0) {
      showTopToast(context, 'Select a transaction first', kind: ToastKind.info);
      return;
    }
    final ok = await showConfirmDialog(
      context,
      title: n == 1 ? 'Delete transaction?' : 'Delete $n transactions?',
      message:
          "This can't be undone, but we'll give you a chance to undo right after.",
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final removed = p.transactions
        .where((t) => _selectedIds.contains(t.id))
        .toList(growable: false);
    final success = await p.deleteTransactions(_selectedIds.toList());
    if (!mounted) return;
    _exitSelection();
    if (!success) {
      showTopToast(context, p.error ?? 'Failed to delete transactions',
          isError: true);
      return;
    }
    showTopToast(
      context,
      '$n transaction${n == 1 ? '' : 's'} deleted',
      onUndo: () => p.restoreTransactions(removed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final txProvider = Provider.of<TransactionProvider>(context);
    final symbol =
        context.select<ProfileProvider, String>((a) => a.currencySymbol);
    final customCats = Provider.of<CategoryProvider>(context).customCategories;
    final filtered = _filtered(txProvider);
    final totalIn = _memoTotals.income;
    final totalOut = _memoTotals.expense;
    final loading = txProvider.isLoading && txProvider.transactions.isEmpty;
    final walletProvider = context.watch<WalletProvider>();
    final walletNames = {for (final w in walletProvider.wallets) w.id: w.name};

    // Inside MainShell a hidden tab runs with tickers off. Only the visible
    // Activity tab may spend a back press, or a selection left open here would
    // swallow back on the other tabs.
    final visible = TickerMode.valuesOf(context).enabled;
    return PopScope(
      canPop: !visible || (!_selectionActive && !_searching),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || !visible) return;
        if (!_selectionActive && !_searching) return;
        TabSwitcher.maybeOf(context)?.claimBack();
        if (_selectionActive) return _exitSelection();
        _search.clear();
        setState(() {
          _searching = false;
          _query = '';
        });
      },
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: _selectionActive
            ? AppTopBar.selection(
                count: _selectedIds.length,
                onClose: _exitSelection,
                onSelectAll: () => setState(
                    () => _selectedIds.addAll(filtered.map((t) => t.id))),
                onDelete: () => _deleteSelected(txProvider),
              )
            : null,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // The nav pill and FAB stay outside the scroll view; they position
            // off the bottom edge.
            ScreenEntrance(
              beginOffset: const Offset(0, 0.04),
              child: CustomScrollView(
                slivers: [
                  if (_selectionActive)
                    const SliverToBoxAdapter(child: SizedBox(height: 12))
                  else
                    SliverToBoxAdapter(
                      child: AuroraHero(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.gutter),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _headerRow(txProvider),
                              if (_searching)
                                Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: _searchSummary(filtered, symbol),
                                )
                              else
                                _heroSummary(txProvider, totalIn, totalOut,
                                    filtered.length, symbol),
                            ],
                          ),
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gutter),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        if (!_selectionActive && !_searching)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: SegmentedToggle<int>(
                                height: 46,
                                filled: true,
                                options: const [
                                  SegmentOption(0, 'All'),
                                  SegmentOption(1, 'Income'),
                                  SegmentOption(2, 'Expenses'),
                                  SegmentOption(3, 'Transfers'),
                                ],
                                value: _filters.typeIndex,
                                onChanged: (i) => setState(() =>
                                    _filters = _filters.copyWith(typeIndex: i)),
                              ),
                            ),
                          ),
                        if (_tagFilter != null && !_selectionActive)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: ActiveFilterBanner(
                                label: 'Filtered by #$_tagFilter',
                                onClear: () =>
                                    setState(() => _tagFilter = null),
                              ),
                            ),
                          ),
                        if (loading)
                          SliverList.builder(
                              itemCount: 6,
                              itemBuilder: (_, __) => const SkeletonListTile())
                        else if (txProvider.loadFailed)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: LoadErrorState(
                                title: "Couldn't load your transactions",
                                message: 'Your records have not changed.',
                                onRetry: () => txProvider.fetchTransactions(
                                    context.read<ProfileProvider>().userId),
                              ),
                            ),
                          )
                        else if (filtered.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: _hasFilters
                                  ? EmptyState(
                                      icon: Symbols.search_rounded,
                                      title: 'No matches.',
                                      subtitle: _query.isEmpty
                                          ? 'Nothing matches the filters\nyou have on right now.'
                                          : 'Nothing matches "$_query".',
                                      actionLabel: 'Clear filters',
                                      onAction: _clearFilters,
                                    )
                                  : EmptyState(
                                      icon: Symbols.add_rounded,
                                      title: 'No transactions yet.',
                                      subtitle:
                                          'Start tracking your first\nexpense or income.',
                                      actionLabel: 'Add transaction',
                                      onAction: () => Navigator.pushNamed(
                                          context, '/add_expense'),
                                    ),
                            ),
                          )
                        else
                          ...transactionGroupSlivers(
                            groups: _memoGroups,
                            currencySymbol: symbol,
                            customCategories: customCats,
                            walletNames: walletNames,
                            defaultWalletId: walletProvider.wallets.isEmpty
                                ? ''
                                : walletProvider.defaultWallet.id,
                            selectedIds: _selectedIds,
                            selectionMode: _selectionActive,
                            useRelativeDayLabels:
                                txProvider.isViewingCurrentMonth,
                            onTap: (tx) => _selectionActive
                                ? setState(() {
                                    _selecting = true;
                                    if (!_selectedIds.add(tx.id)) {
                                      _selectedIds.remove(tx.id);
                                    }
                                  })
                                : Navigator.pushNamed(
                                    context, '/edit_transaction',
                                    arguments: tx),
                            onLongPress: (tx) => setState(() {
                              _selecting = true;
                              _selectedIds.add(tx.id);
                            }),
                            confirmSwipeDelete: (tx) =>
                                _confirmSwipe(tx, txProvider),
                            onSwipeDelete: (tx) =>
                                _deleteSwiped(tx, txProvider),
                            onTagTap: (tag) => setState(() =>
                                _tagFilter = _tagFilter == tag ? null : tag),
                          ),
                        if (_searching && _recentSearches.isNotEmpty)
                          SliverToBoxAdapter(child: _recentChips()),
                        const SliverToBoxAdapter(
                            child: SizedBox(height: kGlassNavClearance)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (!_selectionActive && !_searching)
              Positioned(
                right: 22,
                bottom: kGlassNavClearance,
                child: AppFab(
                  label: 'Add transaction',
                  onPressed: () => Navigator.pushNamed(context, '/add_expense'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Title + round actions, or the expanded search field. The two swap through
  /// an AnimatedSwitcher so the icon appears to morph into the field.
  Widget _headerRow(TransactionProvider p) {
    final colors = context.colors;
    return AnimatedSize(
      duration: AppMotion.of(context, AppMotion.smooth),
      curve: AppMotion.morph,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.smooth),
        switchInCurve: AppMotion.morph,
        child: _searching
            ? Padding(
                key: const ValueKey('search'),
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    CircleIconButton(
                      icon: Symbols.arrow_back_rounded,
                      label: 'Close search',
                      glass: true,
                      onTap: () {
                        _rememberSearch(_query);
                        _search.clear();
                        setState(() {
                          _searching = false;
                          _query = '';
                        });
                      },
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SearchField(
                        controller: _search,
                        autofocus: true,
                        hint: 'Search title, notes, #tag or amount',
                        onChanged: (v) => setState(() => _query = v),
                      ),
                    ),
                  ],
                ),
              )
            : Padding(
                key: const ValueKey('title'),
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              'Activity',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.screenTitle
                                  .copyWith(color: colors.textPrimary),
                            ),
                          ),
                          Text(
                            // Short enough to fit beside three buttons; wraps
                            // rather than cuts off at large text.
                            'Your income and expenses',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            // 75% ink, not textSecondary: AA on the aurora.
                            style: AppTypography.bodyMedium.copyWith(
                                color:
                                    colors.textPrimary.withValues(alpha: 0.75)),
                          ),
                        ],
                      ),
                    ),
                    CircleIconButton(
                      icon: Symbols.search_rounded,
                      label: 'Search transactions',
                      glass: true,
                      onTap: () => setState(() => _searching = true),
                    ),
                    const SizedBox(width: 8),
                    CircleIconButton(
                      icon: Symbols.filter_list_rounded,
                      label: _filters.isActive ? 'Filters, active' : 'Filters',
                      glass: true,
                      badge: _filters.isActive,
                      onTap: () => _openFilters(p),
                    ),
                    const SizedBox(width: 8),
                    CircleIconButton(
                      icon: Symbols.checklist_rounded,
                      label: 'Select transactions',
                      glass: true,
                      onTap: () => setState(() => _selecting = true),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  /// Rounded pill used by the month controls.
  Widget _pill(String text, {IconData? icon, required Color ink}) {
    final colors = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
      decoration: BoxDecoration(
        // Frosted, like Home's chips: the pills sit on the aurora.
        color: colors.surface.withValues(alpha: colors.isDark ? 0.32 : 0.6),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
            color: colors.isDark
                ? Colors.white.withValues(alpha: 0.12)
                : colors.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 20, color: colors.lavender),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelLarge.copyWith(color: ink)),
        ),
        const SizedBox(width: 2),
        Icon(Symbols.expand_more_rounded, size: 18, color: ink),
      ]),
    );
  }

  /// Month picker (last 12 months) and This / Last Month shortcuts. The month
  /// is the provider's, so Home and Analytics follow it.
  Widget _monthHeader(TransactionProvider p) {
    final colors = context.colors;
    final now = DateTime.now();
    final months = [
      for (var i = 0; i < 12; i++) DateTime(now.year, now.month - i)
    ];
    final m = p.selectedMonth;
    final ago = (now.year - m.year) * 12 + now.month - m.month;
    final label = DateFormat('MMMM yyyy').format(m);
    // Wrap, not Row: both pills keep their natural width and the shortcut
    // drops to its own line at large text. Full width, or spaceBetween has
    // no room to push the shortcut right.
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          PopupMenuButton<DateTime>(
            tooltip: 'Month: $label',
            onSelected: p.setSelectedMonth,
            itemBuilder: (context) => [
              for (final d in months)
                menuChoice(context,
                    value: d,
                    label: DateFormat('MMMM yyyy').format(d),
                    selected: d.year == p.selectedMonth.year &&
                        d.month == p.selectedMonth.month),
            ],
            child: _pill(label,
                icon: Symbols.calendar_month_rounded, ink: colors.textPrimary),
          ),
          PopupMenuButton<int>(
            tooltip: 'Jump to month',
            onSelected: (i) => p.setSelectedMonth(months[i]),
            itemBuilder: (context) => [
              menuChoice(context,
                  value: 0, label: 'This Month', selected: ago == 0),
              menuChoice(context,
                  value: 1, label: 'Last Month', selected: ago == 1),
            ],
            child: _pill(
                switch (ago) {
                  0 => 'This Month',
                  1 => 'Last Month',
                  _ => '$ago months ago',
                },
                ink: colors.lavender),
          ),
        ],
      ),
    );
  }

  /// Month row, Income / Expenses chips and the net, on the aurora. The
  /// totals follow every filter but the type; a chip tap shows only its
  /// type, and a second tap shows all again.
  Widget _heroSummary(TransactionProvider p, double totalIn, double totalOut,
      int count, String symbol) {
    final colors = context.colors;
    final net = totalIn - totalOut;
    String money(double v) =>
        AppMoneyFormat.currency(symbol, v, decimalDigits: 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        _monthHeader(p),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, box) {
          final half = (box.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              GlassStatChip(
                icon: Symbols.arrow_upward_rounded,
                label: 'Income',
                amount: '+${money(totalIn)}',
                tone: colors.income,
                minWidth: half,
                selected: _filters.typeIndex == 1,
                onTap: () => _toggleType(1),
              ),
              GlassStatChip(
                icon: Symbols.arrow_downward_rounded,
                label: 'Expenses',
                amount: '−${money(totalOut)}',
                tone: colors.expense,
                minWidth: half,
                selected: _filters.typeIndex == 2,
                onTap: () => _toggleType(2),
              ),
            ],
          );
        }),
        const SizedBox(height: 10),
        Text(
          'Net ${net < 0 ? '−' : '+'}${money(net.abs())} · '
          '$count transaction${count == 1 ? '' : 's'}',
          style: AppTypography.bodySmall.copyWith(
              color: colors.textPrimary.withValues(alpha: 0.75),
              fontFeatures: AppTypography.tabular),
        ),
      ],
    );
  }

  void _toggleType(int type) => setState(() => _filters =
      _filters.copyWith(typeIndex: _filters.typeIndex == type ? 0 : type));

  Widget _searchSummary(List<TransactionModel> results, String symbol) {
    final colors = context.colors;
    final total = results.fold(0.0, (s, t) => s + t.amount);
    // 75% ink, not textSecondary: AA on the aurora.
    final onAurora = colors.textPrimary.withValues(alpha: 0.75);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('${results.length} result${results.length == 1 ? '' : 's'}',
              style: AppTypography.bodySmall.copyWith(color: onAurora)),
          RichText(
            text: TextSpan(
              style: AppTypography.bodySmall.copyWith(color: onAurora),
              children: [
                TextSpan(
                  text:
                      AppMoneyFormat.currency(symbol, total, decimalDigits: 0),
                  style: AppTypography.moneyStyle(MoneySize.body)
                      .copyWith(fontSize: 13, color: colors.textPrimary),
                ),
                const TextSpan(text: ' total'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _recentChips() {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 22, 6, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Recent searches',
              style: AppTypography.labelLarge
                  .copyWith(color: colors.textSecondary)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final term in _recentSearches)
                Tappable(
                  minSize: 36,
                  radius: AppRadius.full,
                  onTap: () {
                    _search.text = term;
                    setState(() => _query = term);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: colors.surfaceVariant,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Text(term,
                        style: AppTypography.labelMedium
                            .copyWith(color: colors.textPrimary)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
