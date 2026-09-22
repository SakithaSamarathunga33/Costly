import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/empty_state.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('shows title, subtitle, and action button', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: EmptyState(
          icon: Symbols.receipt_long_rounded,
          title: 'No transactions yet',
          subtitle: 'Add your first expense to get started',
          actionLabel: 'Add Expense',
          onAction: () => tapped = true,
        ),
      ),
    ));
    expect(find.text('No transactions yet'), findsOneWidget);
    await tester.tap(find.text('Add Expense'));
    expect(tapped, isTrue);
  });
}
