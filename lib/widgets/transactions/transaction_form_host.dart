import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/transaction_model.dart';
import '../../providers/budget_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../providers/wallet_provider.dart';
import '../../utils/category_dependents.dart';
import '../../utils/category_order.dart';
import '../../utils/fx_rates.dart';
import '../../utils/top_toast.dart';
import '../inputs/category_selector.dart';
import '../inputs/wallet_picker.dart';
import 'transaction_form.dart';

class TransactionFormHost extends StatefulWidget {
  const TransactionFormHost({
    super.key,
    required this.initialType,
    required this.submitLabel,
    required this.onSubmit,
    this.allowTypeSwitch = false,
    this.initial,
    this.lastDate,
    this.initialCategory,
    this.draft,
    this.foreign,
  });

  final String initialType;
  final String submitLabel;
  final Future<bool> Function(
      BuildContext context, TransactionFormResult result) onSubmit;
  final bool allowTypeSwitch;
  final TransactionModel? initial;
  final DateTime? lastDate;
  final String? initialCategory;

  /// Starting values for a new transaction (from a bank SMS); unlike
  /// [initial] it does not make this an edit.
  final TransactionModel? draft;

  /// The bank's charge when it was in another currency, with its rate.
  final ForeignCharge? foreign;

  @override
  State<TransactionFormHost> createState() => _TransactionFormHostState();
}

class _TransactionFormHostState extends State<TransactionFormHost> {
  /// Wallet the user picked last time; the pill starts there.
  static const _lastWalletKey = 'last_wallet_id';
  String? _lastWalletId;

  /// Home's eye: while its amounts are hidden, so is what is left here. True
  /// until the setting is read.
  bool _hideBudget = true;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) {
        setState(() {
          _lastWalletId = prefs.getString(_lastWalletKey);
          _hideBudget = prefs.getBool('hide_balance') ?? false;
        });
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = Provider.of<ProfileProvider>(context, listen: false);
      if (auth.userId.isNotEmpty) {
        Provider.of<CategoryProvider>(context, listen: false)
            .fetchCustomCategories(auth.userId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<ProfileProvider>(context);
    final cats = Provider.of<CategoryProvider>(context);
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    final walletProvider = Provider.of<WalletProvider>(context);
    final wallets = [
      for (final w in walletProvider.wallets)
        WalletOption(
            id: w.id,
            name: w.name,
            iconKey: w.icon,
            colorValue: w.color,
            bank: w.bank),
    ];
    final defaultId =
        walletProvider.wallets.isEmpty ? null : walletProvider.defaultWallet.id;
    // Editing keeps the stored wallet (null = the default); a new row starts
    // on the last-used wallet when it still exists, else the default.
    final lastKnown =
        _lastWalletId != null && walletProvider.byId(_lastWalletId) != null;
    final draftWallet = widget.draft?.walletId;
    final initialWalletId = widget.initial != null
        ? widget.initial!.walletId ?? defaultId
        : draftWallet != null && walletProvider.byId(draftWallet) != null
            ? draftWallet
            : (lastKnown ? _lastWalletId : defaultId);

    final now = DateTime.now();
    final budget = Provider.of<BudgetProvider>(context).budget;
    final limit =
        budget != null && budget.year == now.year && budget.month == now.month
            ? budget.overall
            : 0.0;

    return TransactionForm(
      // Nothing without the month's real spending: a failed load reads as 0.
      monthBudget: _hideBudget ||
              limit <= 0 ||
              !txProvider.hasLoaded ||
              txProvider.loadFailed
          ? null
          : (limit: limit, spent: txProvider.totalForMonth(now, 'expense')),
      initialType: widget.initialType,
      submitLabel: widget.submitLabel,
      currencySymbol: auth.currencySymbol,
      allowTypeSwitch: widget.allowTypeSwitch,
      initial: widget.initial,
      lastDate: widget.lastDate,
      initialCategory: widget.initialCategory,
      draft: widget.draft,
      foreign: widget.foreign,
      wallets: wallets,
      initialWalletId: initialWalletId,
      recentCategories: usageOrder(txProvider.allTransactions),
      guessCategory: (type, title) =>
          categoryForTitle(txProvider.allTransactions, type, title),
      // Big enough to read the small print on a receipt, small enough to
      // upload quickly on mobile data.
      pickReceipt: (source) => ImagePicker()
          .pickImage(source: source, maxWidth: 1600, imageQuality: 70),
      categoriesFor: (type) => (type == 'expense'
              ? cats.allExpenseCategories
              : cats.allIncomeCategories)
          .map(CategoryOption.fromMap)
          .toList(),
      usageCount: (type, option) => txProvider.allTransactions
          .where((t) => t.type == type && t.category == option.name)
          .length,
      onCreateCategory: (type, r) => cats.addCustomCategory(
        userId: auth.userId,
        name: r.name,
        icon: r.iconKey,
        color: r.colorValue,
        type: type,
      ),
      onUpdateCategory: (type, option, r) async {
        final shared = cats.nameTaken(option.name, type, exceptId: option.id);
        final ok = await cats.updateCustomCategory(
          userId: auth.userId,
          categoryId: option.id!,
          name: r.name,
          icon: r.iconKey,
          color: r.colorValue,
          type: type,
          keepRelated: shared,
        );
        if (ok && !shared && option.name != r.name) {
          await txProvider.renameCategoryInTransactions(
            userId: auth.userId,
            oldCategory: option.name,
            newCategory: r.name,
            type: type,
          );
          if (mounted) await reloadCategoryDependents(this.context);
        }
        return ok;
      },
      onDeleteCategory: (type, option) async {
        // An old duplicate name: its rows belong to the other category too.
        final shared = cats.nameTaken(option.name, type, exceptId: option.id);
        final deleted = shared ||
            await txProvider.deleteTransactionsByCategory(
                auth.userId, option.name, type);
        if (!deleted) {
          if (mounted) {
            showTopToast(
                this.context, txProvider.error ?? 'Failed to delete category',
                isError: true);
          }
          return false;
        }
        final ok = await cats.deleteCustomCategory(
            userId: auth.userId, categoryId: option.id!, keepRelated: shared);
        if (ok && mounted) await reloadCategoryDependents(this.context);
        return ok;
      },
      onSubmit: (result) async {
        final ok = await widget.onSubmit(context, result);
        if (ok && result.walletId != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_lastWalletKey, result.walletId!);
        }
        return ok;
      },
    );
  }
}
