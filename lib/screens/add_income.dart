import 'package:flutter/material.dart';
import '../services/cloudinary_service.dart';
import '../widgets/layout/sheet_screen.dart';
import 'add_expense.dart';
import '../widgets/transactions/transaction_form.dart';
import '../widgets/transactions/transaction_form_host.dart';

class AddIncomeScreen extends StatelessWidget {
  const AddIncomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cat = ModalRoute.of(context)?.settings.arguments;
    return SheetScreen(
      title: 'Add Transaction',
      subtitle: 'Track your money, build a better tomorrow.',
      action: CloudinaryService.isConfigured ? const ScanReceiptButton() : null,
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
