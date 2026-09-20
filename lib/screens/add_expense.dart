import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../utils/top_toast.dart';
import '../widgets/layout/app_scaffold.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/transactions/transaction_form.dart';
import '../widgets/transactions/transaction_form_host.dart';

class AddExpenseScreen extends StatelessWidget {
  const AddExpenseScreen({super.key});

  static Future<bool> _submit(BuildContext context, TransactionFormResult r) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    final ok = await txProvider.addExpense(
      userId: auth.userId,
      title: r.title,
      amount: r.amount,
      category: r.category,
      date: r.date,
      notes: r.notes,
      tags: r.tags,
    );
    if (!context.mounted) return ok;
    if (ok) {
      showTopToast(context, 'Expense added successfully');
      Navigator.pop(context);
    } else {
      showTopToast(context, txProvider.error ?? 'Failed to add expense', isError: true);
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final cat = ModalRoute.of(context)?.settings.arguments;
    return AppScaffold(
      topBar: const AppTopBar.standard(title: 'Add Expense', closeIcon: true),
      body: TransactionFormHost(
        initialType: 'expense',
        initialCategory: cat is String ? cat : null,
        submitLabel: 'Save Expense',
        onSubmit: _submit,
      ),
    );
  }
}
