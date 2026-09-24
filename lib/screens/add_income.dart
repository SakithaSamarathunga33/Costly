import 'package:flutter/material.dart';
import '../widgets/layout/sheet_screen.dart';
import 'add_expense.dart';
import '../widgets/transactions/transaction_form_host.dart';

class AddIncomeScreen extends StatelessWidget {
  const AddIncomeScreen({super.key});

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
        // Same save path as the expense sheet: the toggle can switch type.
        onSubmit: AddExpenseScreen.submitNew,
      ),
    );
  }
}
