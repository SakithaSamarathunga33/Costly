import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/transaction_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../utils/top_toast.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/transactions/transaction_form.dart';
import '../widgets/transactions/transaction_form_host.dart';
import 'package:material_symbols_icons/symbols.dart';

class EditTransactionScreen extends StatelessWidget {
  final TransactionModel transaction;

  const EditTransactionScreen({super.key, required this.transaction});

  Future<bool> _submit(BuildContext context, TransactionFormResult r) async {
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    final ok = await txProvider.updateTransaction(transaction.copyWith(
      title: r.title,
      amount: r.amount,
      type: r.type,
      category: r.category,
      date: r.date,
      notes: r.notes,
      tags: r.tags,
    ));
    if (!context.mounted) return ok;
    if (ok) {
      showTopToast(context, 'Transaction updated successfully');
      Navigator.pop(context);
    } else {
      showTopToast(context, txProvider.error ?? 'Failed to update transaction', isError: true);
    }
    return ok;
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete this transaction?',
      message: "This can't be undone, but we'll give you a chance to undo right after.",
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    final success = await txProvider.deleteTransaction(transaction.id);
    if (!context.mounted) return;
    if (!success) {
      showTopToast(context, txProvider.error ?? 'Failed to delete transaction', isError: true);
      return;
    }
    Navigator.pop(context);
    showTopToast(
      context,
      'Transaction deleted',
      onUndo: () => txProvider.restoreTransactions([transaction]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      topBar: AppTopBar.standard(
        title: 'Edit Transaction',
        closeIcon: true,
        actions: [
          IconButton(
            tooltip: 'Delete',
            icon: Icon(Symbols.delete_rounded, size: 23, color: context.colors.danger),
            onPressed: () => _delete(context),
          ),
        ],
      ),
      body: TransactionFormHost(
        initialType: transaction.type,
        initial: transaction,
        allowTypeSwitch: true,
        submitLabel: 'Save Changes',
        lastDate: DateTime.now().add(const Duration(days: 3650)),
        onSubmit: _submit,
      ),
    );
  }
}
