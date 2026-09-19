import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/transaction_model.dart';
import '../providers/transaction_provider.dart';
import '../utils/top_toast.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/transactions/transaction_form.dart';
import '../widgets/transactions/transaction_form_host.dart';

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

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      topBar: const AppTopBar.standard(title: 'Edit Transaction'),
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
