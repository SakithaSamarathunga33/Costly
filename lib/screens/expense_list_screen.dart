import 'package:flutter/material.dart';
import 'transaction_type_list_screen.dart';

class ExpenseListScreen extends StatelessWidget {
  const ExpenseListScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const TransactionTypeListScreen(type: 'expense');
}
