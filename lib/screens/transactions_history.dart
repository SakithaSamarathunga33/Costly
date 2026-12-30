import '../widgets/feedback/tappable.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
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
import '../widgets/layout/top_fade.dart';
import '../widgets/money/in_out_row.dart';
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
  final _scroll = ScrollController();

  bool get _selectionActive => _selecting || _selectedIds.isNotEmpty;

  /// Typing a search or choosing dates looks past the month on screen.
  bool get _searchesAll => _query.trim().isNotEmpty;

  /// The dates the list is limited to; [kAllTime] when it is not.
  DateTimeRange _period(TransactionProvider p) =>
      _filters.range ?? (_searchesAll ? kAllTime : monthRange(p.selectedMonth));

  void _clearRange() =>
      setState(() => _filters = _filters.copyWith(clearRange: true));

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
    _scroll.dispose();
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
      filters.range != null || _searchesAll
          ? p.allTransactions
          : p.transactions,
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
    // From every month: the dates chosen here can reach any of them.
    final rows = p.allTransactions;
    final cats = <String>{for (final t in rows) t.category}.toList()..sort();
    final maxAmount = rows.isEmpty
        ? 100000.0
        : rows.map((t) => t.amount).reduce((a, b) => a > b ? a : b);
    final result = await showTransactionFilterSheet(
      context,
      initial: _filters,
      categories: cats,
      amountCeiling: maxAmount,
      month: p.selectedMonth,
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
    final removed = p.allTransactions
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
    final loading = txProvider.isLoading && txProvider.allTransactions.isEmpty;
    final walletProvider = context.watch<WalletProvider>();
    final walletNames = {for (final w in walletProvider.wallets) w.id: w.name};

    // Inside MainShell a hidden tab runs with tickers off. Only the visible
    // Activity tab may spend a back press, or a selection left open here would
    // swallow back on the other tabs.
    final visible = TickerMode.valuesOf(context).enabled;
    // One argument, so the list below keeps its shape.
    Widget pinned(Widget list) => TopFade(
          list,
          barHeight: _barHeight,
          solid: _selectionActive,
          bar: (scrolled) => _topBar(txProvider, filtered, scrolled),
        );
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
        body: Stack(
          fit: StackFit.expand,
          children: [
            // The nav pill and FAB stay outside the scroll view; they position
            // off the bottom edge.
            pinned(ScreenEntrance(
              beginOffset: const Offset(0, 0.04),
              child: CustomScrollView(
                controller: _scroll,
                slivers: [
                  TopFadeInset(
                      height: MediaQuery.paddingOf(context).top + _barHeight),
                  SliverToBoxAdapter(
                    child: AuroraHero(
                      child: _asideWhileSelecting(Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.gutter),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // The pinned title row sits here.
                            const SizedBox(height: _barHeight - 10),
                            if (_searching)
                              Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: _searchSummary(
                                    txProvider, filtered, symbol),
                              )
                            else
                              _heroSummary(txProvider, totalIn, totalOut,
                                  filtered.length, symbol),
                          ],
                        ),
                      )),
                    ),
                  ),
                  SliverPadding(
                    // Rows pad themselves by 6, so their icons line up with
                    // the gutter.
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.gutter - 6),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        if (!_searching)
                          SliverToBoxAdapter(
                            child: _asideWhileSelecting(Padding(
                              padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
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
                            )),
                          ),
                        if (_tagFilter != null)
                          SliverToBoxAdapter(
                            child: _asideWhileSelecting(Padding(
                              padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
                              child: ActiveFilterBanner(
                                label: 'Filtered by #$_tagFilter',
                                onClear: () =>
                                    setState(() => _tagFilter = null),
                              ),
                            )),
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
                              child: _emptyState(txProvider),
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
                            monthHeadings: _memoGroups.isNotEmpty &&
                                (_searchesAll ||
                                    _filters.range == kAllTime ||
                                    !DateUtils.isSameMonth(
                                        _memoGroups.first.day,
                                        _memoGroups.last.day)),
                            useRelativeDayLabels: _searchesAll ||
                                _filters.range != null ||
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
                          SliverToBoxAdapter(
                              child: _asideWhileSelecting(_recentChips())),
                        const SliverToBoxAdapter(
                            child: SizedBox(height: kGlassNavClearance)),
                      ],
                    ),
                  ),
                ],
              ),
            )),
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

  /// Height of the pinned bar under the status bar: the selection bar's own.
  static const double _barHeight = 64;

  /// The header stays where it is while selecting, so the rows do not move,
  /// but a filter changed now would hide rows that are still selected.
  Widget _asideWhileSelecting(Widget child) => IgnorePointer(
        ignoring: _selectionActive,
        child: ExcludeFocus(
          excluding: _selectionActive,
          child: ExcludeSemantics(
            excluding: _selectionActive,
            child: AnimatedOpacity(
              opacity: _selectionActive ? 0.4 : 1,
              duration: AppMotion.of(context, AppMotion.normal),
              curve: AppMotion.standard,
              child: child,
            ),
          ),
        ),
      );

  /// The pinned bar: title and actions, the search field, or the selection
  /// bar, cross-fading in the same place.
  Widget _topBar(TransactionProvider p, List<TransactionModel> filtered,
      ValueListenable<double> scrolled) {
    Widget row(Key key, List<Widget> children) => Padding(
          key: key,
          padding: EdgeInsets.fromLTRB(AppSpacing.gutter,
              MediaQuery.paddingOf(context).top + 8, AppSpacing.gutter, 0),
          child: Row(children: children),
        );
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.normal),
      switchInCurve: AppMotion.standard,
      child: _selectionActive
          ? AppTopBar.selection(
              key: const ValueKey('selection'),
              count: _selectedIds.length,
              onClose: _exitSelection,
              onSelectAll: () => setState(
                  () => _selectedIds.addAll(filtered.map((t) => t.id))),
              onDelete: () => _deleteSelected(p),
            )
          : _searching
              ? row(const ValueKey('search'), _searchRow())
              : row(const ValueKey('title'), _titleRow(p, scrolled)),
    );
  }

  List<Widget> _searchRow() => [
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
            // Back from selecting with a search typed: leave the keyboard down.
            autofocus: _query.isEmpty,
            hint: 'Search title, notes, #tag or amount',
            onChanged: (v) {
              setState(() => _query = v);
              // Search opens from anywhere: show the results from the first.
              if (_scroll.hasClients) _scroll.jumpTo(0);
            },
          ),
        ),
      ];

  List<Widget> _titleRow(
          TransactionProvider p, ValueListenable<double> scrolled) =>
      [
        Expanded(
          child: Semantics(
            header: true,
            // Large on the sky, slimmer once the rows run beneath it.
            child: ValueListenableBuilder(
              valueListenable: scrolled,
              builder: (context, y, title) => Transform.scale(
                scale: 1 - 0.28 * (y / 72).clamp(0.0, 1.0),
                alignment: Alignment.centerLeft,
                child: title,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Activity',
                  style: AppTypography.screenTitle
                      .copyWith(color: context.colors.textPrimary),
                ),
              ),
            ),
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
      ];

  /// The month picker's frosted pill.
  Widget _pill(String text) {
    final colors = context.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: colors.isDark ? 0.32 : 0.6),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
            color: colors.isDark
                ? Colors.white.withValues(alpha: 0.12)
                : colors.border),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: Text(text,
              // Two for a date range at 2x text.
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  AppTypography.labelLarge.copyWith(color: colors.textPrimary)),
        ),
        const SizedBox(width: 6),
        Icon(Symbols.expand_more_rounded, size: 20, color: colors.textPrimary),
      ]),
    );
  }

  /// Month picker (last 12 months). The month is the provider's, so Home and
  /// Analytics follow it. A date range chosen in Filters takes the pill over
  /// until it is cleared or a month is picked.
  Widget _monthPicker(TransactionProvider p) {
    final now = DateTime.now();
    final m = p.selectedMonth;
    final range = _filters.range;
    final label = periodLabel(range ?? monthRange(m));
    final menu = PopupMenuButton<DateTime>(
      tooltip: range == null ? 'Month: $label' : 'Dates: $label',
      onSelected: (month) {
        _clearRange();
        p.setSelectedMonth(month);
      },
      itemBuilder: (context) => [
        for (var i = 0; i < 12; i++)
          if (DateTime(now.year, now.month - i) case final d)
            menuChoice(context,
                value: d,
                label: DateFormat('MMMM yyyy').format(d),
                selected: range == null && DateUtils.isSameMonth(d, m)),
      ],
      child: _pill(label),
    );
    return Row(children: [
      Flexible(child: menu),
      if (range != null) ...[
        const SizedBox(width: 8),
        CircleIconButton(
          icon: Symbols.close_rounded,
          label: 'Clear dates',
          glass: true,
          onTap: _clearRange,
        ),
      ],
    ]);
  }

  /// Month, In / Out and the net, on the sky. The totals follow every filter
  /// but the type; a tap on a side shows only its type, a second tap all.
  Widget _heroSummary(TransactionProvider p, double totalIn, double totalOut,
      int count, String symbol) {
    final colors = context.colors;
    final net = totalIn - totalOut;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        _monthPicker(p),
        const SizedBox(height: 18),
        InOutRow(
          income: totalIn,
          expenses: totalOut,
          currencySymbol: symbol,
          inSelected: _filters.typeIndex == 1,
          outSelected: _filters.typeIndex == 2,
          onIn: () => _toggleType(1),
          onOut: () => _toggleType(2),
        ),
        const SizedBox(height: 10),
        Text(
          'Net ${net < 0 ? '−' : '+'}'
          '${AppMoneyFormat.currency(symbol, net.abs(), decimalDigits: 0)} · '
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

  /// Names the period whenever one limits the list, so "nothing here" is never
  /// read as "nothing anywhere".
  Widget _emptyState(TransactionProvider p) {
    if (p.allTransactions.isEmpty) {
      return EmptyState(
        icon: Symbols.add_rounded,
        title: 'No transactions yet.',
        subtitle: 'Start tracking your first\nexpense or income.',
        actionLabel: 'Add transaction',
        onAction: () => Navigator.pushNamed(context, '/add_expense'),
      );
    }
    final when = periodPhrase(_period(p));
    final otherFilters =
        _tagFilter != null || _filters.copyWith(clearRange: true).isActive;
    if (!_searchesAll && !otherFilters) {
      final ranged = _filters.range != null;
      return EmptyState(
        icon: ranged ? Symbols.calendar_today_rounded : Symbols.add_rounded,
        title: 'No transactions.',
        subtitle: 'Nothing recorded $when.',
        actionLabel: ranged ? 'Clear dates' : 'Add transaction',
        onAction: ranged
            ? _clearRange
            : () => Navigator.pushNamed(context, '/add_expense'),
      );
    }
    final widen =
        _searchesAll && _filters.range != null && _filters.range != kAllTime;
    return EmptyState(
      icon: Symbols.search_rounded,
      title: 'No matches.',
      subtitle: !_searchesAll
          ? 'Nothing matches your filters $when.'
          : 'Nothing matches "${_query.trim()}" $when'
              '${otherFilters ? ' with your other filters on' : ''}.',
      actionLabel: widen ? 'All months' : 'Clear filters',
      onAction: widen ? _clearRange : _clearFilters,
    );
  }

  Widget _searchSummary(
      TransactionProvider p, List<TransactionModel> results, String symbol) {
    final period = _period(p);
    final when = period == kAllTime && results.isNotEmpty
        ? 'across all months'
        : periodPhrase(period);
    final colors = context.colors;
    final total = results.fold(0.0, (s, t) => s + t.amount);
    // 75% ink, not textSecondary: AA on the aurora.
    final onAurora = colors.textPrimary.withValues(alpha: 0.75);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: SizedBox(
        width: double.infinity,
        // Wraps so a long total never squeezes the period at large text.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                  '${results.length} result${results.length == 1 ? '' : 's'} $when',
                  style: AppTypography.bodySmall.copyWith(color: onAurora)),
            ),
            Text.rich(
              TextSpan(
                style: AppTypography.bodySmall.copyWith(color: onAurora),
                children: [
                  TextSpan(
                    text: AppMoneyFormat.currency(symbol, total,
                        decimalDigits: 0),
                    style: AppTypography.moneyStyle(MoneySize.body)
                        .copyWith(fontSize: 13, color: colors.textPrimary),
                  ),
                  const TextSpan(text: ' total'),
                ],
              ),
            ),
          ],
        ),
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
