import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/transaction_provider.dart';
import '../services/cloudinary_service.dart';
import '../theme/app_colors.dart';
import '../widgets/feedback/confirm_dialog.dart';
import '../utils/receipt_upload.dart';
import '../utils/top_toast.dart';
import '../widgets/layout/sheet_screen.dart';
import '../widgets/transactions/transaction_form.dart';
import '../widgets/transactions/split_delete_dialog.dart';
import '../widgets/transactions/transaction_form_host.dart';
import 'transfer_sheet.dart';
import 'package:material_symbols_icons/symbols.dart';

class EditTransactionScreen extends StatelessWidget {
  final TransactionModel transaction;

  const EditTransactionScreen({super.key, required this.transaction});

  Future<bool> _submit(BuildContext context, TransactionFormResult r) async {
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    // A new photo replaces the link; if its upload fails the old link stays.
    final uploaded = await uploadReceiptOrNull(r.receiptFile,
        (f) => CloudinaryService().uploadImage(f, folder: 'costly/receipts'));
    final receiptLost = r.receiptFile != null && uploaded == null;
    final ok = await txProvider.updateTransaction(transaction.copyWith(
      title: r.title,
      amount: r.amount,
      type: r.type,
      category: r.category,
      date: r.date,
      notes: r.notes,
      tags: r.tags,
      walletId: r.walletId,
      receiptUrl: resolveReceiptUrl(
          picked: r.receiptFile != null,
          uploaded: uploaded,
          kept: r.receiptUrl),
    ));
    if (!context.mounted) return ok;
    if (ok) {
      showTopToast(
          context,
          receiptLost
              ? 'Saved — new receipt not attached'
              : 'Transaction updated successfully',
          isError: receiptLost);
      Navigator.pop(context);
    } else {
      showTopToast(context, txProvider.error ?? 'Failed to update transaction',
          isError: true);
    }
    return ok;
  }

  Future<void> _delete(BuildContext context) async {
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    final parts = transaction.splitId == null
        ? const <TransactionModel>[]
        : txProvider.splitParts(transaction.splitId!);
    if (parts.length > 1) {
      final choice = await showSplitDeleteChoice(context, parts: parts.length);
      if (choice == null || !context.mounted) return;
      if (choice == SplitDeleteChoice.bill) {
        final success = await txProvider
            .deleteTransactions(parts.map((t) => t.id).toList());
        if (!context.mounted) return;
        if (!success) {
          showTopToast(
              context, txProvider.error ?? 'Failed to delete transaction',
              isError: true);
          return;
        }
        Navigator.pop(context);
        showTopToast(context, 'Split bill deleted',
            onUndo: () => txProvider.restoreTransactions(parts));
        return;
      }
      return _deleteOne(context, txProvider);
    }
    final ok = await showConfirmDialog(
      context,
      title: 'Delete this transaction?',
      message:
          "This can't be undone, but we'll give you a chance to undo right after.",
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    return _deleteOne(context, txProvider);
  }

  Future<void> _deleteOne(
      BuildContext context, TransactionProvider txProvider) async {
    final success = await txProvider.deleteTransaction(transaction.id);
    if (!context.mounted) return;
    if (!success) {
      showTopToast(context, txProvider.error ?? 'Failed to delete transaction',
          isError: true);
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
    // A transfer has no category or type toggle; it edits in its own sheet.
    if (transaction.isTransfer) return TransferSheet(initial: transaction);
    return SheetScreen(
      title: 'Edit Transaction',
      subtitle: 'Change the details or delete it.',
      action: IconButton(
        tooltip: 'Delete',
        icon: Icon(Symbols.delete_rounded,
            size: 22, color: context.colors.danger),
        onPressed: () => _delete(context),
      ),
      child: TransactionFormHost(
        initialType: transaction.type,
        initial: transaction,
        // A split part stays an expense: as income it would still be deleted
        // with its bill.
        allowTypeSwitch: transaction.splitId == null,
        submitLabel: 'Save changes',
        lastDate: DateTime.now().add(const Duration(days: 3650)),
        onSubmit: _submit,
      ),
    );
  }
}
