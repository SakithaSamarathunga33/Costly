// test/widgets/money/stat_card_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:expense_tracker/widgets/money/stat_card.dart';

void main() {
  testWidgets('renders label and amount', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: StatCard(icon: Icons.arrow_downward, label: 'RECEIVED', amount: 500, type: MoneyType.income),
      ),
    ));
    expect(find.text('RECEIVED'), findsOneWidget);
    expect(find.text('+\$ 500.00'), findsOneWidget);
  });
}
