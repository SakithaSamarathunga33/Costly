import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/transaction_provider.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/success_overlay.dart';
import '../widgets/layout/sheet_screen.dart';
import '../widgets/transactions/transaction_form.dart';
import '../widgets/transactions/transaction_form_host.dart';

class AddIncomeScreen extends StatelessWidget {
  const AddIncomeScreen({super.key});

  static Future<bool> _submit(BuildContext context, TransactionFormResult r) async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final txProvider = Provider.of<TransactionProvider>(context, listen: false);
    final isIncome = r.type == 'income';
    final ok = isIncome
        ? await txProvider.addIncome(
            userId: auth.userId,
            title: r.title,
            amount: r.amount,
            category: r.category,
            date: r.date,
            notes: r.notes,
            tags: r.tags,
          )
        : await txProvider.addExpense(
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
      await showSuccessOverlay(
        context,
        message: isIncome ? 'Income added' : 'Expense added',
        amount: r.amount,
        currencySymbol: auth.currencySymbol,
        caption: r.category,
      );
      if (context.mounted) Navigator.pop(context);
    } else {
      showTopToast(context, txProvider.error ?? 'Failed to add transaction', isError: true);
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final cat = ModalRoute.of(context)?.settings.arguments;
    return SheetScreen(
      title: 'Add transaction',
      child: TransactionFormHost(
        initialType: 'income',
        initialCategory: cat is String ? cat : null,
        submitLabel: 'Save income',
        allowTypeSwitch: true,
        onSubmit: _submit,
      ),
    );
  }
}
