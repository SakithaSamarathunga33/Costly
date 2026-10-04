import 'package:flutter/material.dart';
import 'transaction_type_list_screen.dart';

class IncomeListScreen extends StatelessWidget {
  const IncomeListScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const TransactionTypeListScreen(type: 'income');
}
