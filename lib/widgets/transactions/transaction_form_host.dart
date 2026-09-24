import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../models/transaction_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../services/cloudinary_service.dart';
import '../../utils/top_toast.dart';
import '../inputs/category_selector.dart';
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
  });

  final String initialType;
  final String submitLabel;
  final Future<bool> Function(BuildContext context, TransactionFormResult result) onSubmit;
  final bool allowTypeSwitch;
  final TransactionModel? initial;
  final DateTime? lastDate;
  final String? initialCategory;

  @override
  State<TransactionFormHost> createState() => _TransactionFormHostState();
}

class _TransactionFormHostState extends State<TransactionFormHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = Provider.of<AuthProvider>(context, listen: false);
      if (auth.userId.isNotEmpty) {
        Provider.of<CategoryProvider>(context, listen: false).fetchCustomCategories(auth.userId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final cats = Provider.of<CategoryProvider>(context);
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);

    return TransactionForm(
      initialType: widget.initialType,
      submitLabel: widget.submitLabel,
      currencySymbol: auth.currencySymbol,
      allowTypeSwitch: widget.allowTypeSwitch,
      initial: widget.initial,
      lastDate: widget.lastDate,
      initialCategory: widget.initialCategory,
      receiptsEnabled: CloudinaryService.isConfigured,
      // Big enough to read the small print on a receipt, small enough to
      // upload quickly on mobile data.
      pickReceipt: (source) => ImagePicker()
          .pickImage(source: source, maxWidth: 1600, imageQuality: 70),
      categoriesFor: (type) => (type == 'expense' ? cats.allExpenseCategories : cats.allIncomeCategories)
          .map(CategoryOption.fromMap)
          .toList(),
      onCreateCategory: (type, r) => cats.addCustomCategory(
        userId: auth.userId,
        name: r.name,
        icon: r.iconKey,
        color: r.colorValue,
        type: type,
      ),
      onUpdateCategory: (type, option, r) async {
        final ok = await cats.updateCustomCategory(
          userId: auth.userId,
          categoryId: option.id!,
          name: r.name,
          icon: r.iconKey,
          color: r.colorValue,
          type: type,
        );
        if (ok && option.name != r.name) {
          await txProvider.renameCategoryInTransactions(
            userId: auth.userId,
            oldCategory: option.name,
            newCategory: r.name,
            type: type,
          );
        }
        return ok;
      },
      onDeleteCategory: (type, option) async {
        final deleted = await txProvider.deleteTransactionsByCategory(
            auth.userId, option.name, type);
        if (!deleted) {
          if (mounted) {
            showTopToast(this.context, txProvider.error ?? 'Failed to delete category',
                isError: true);
          }
          return false;
        }
        return cats.deleteCustomCategory(userId: auth.userId, categoryId: option.id!);
      },
      onSubmit: (result) => widget.onSubmit(context, result),
    );
  }
}
