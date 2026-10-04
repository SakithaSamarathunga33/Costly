import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/progress/progress_bar_with_label.dart';

void main() {
  testWidgets('shows "Over by" caption once spend exceeds the limit',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: ProgressBarWithLabel(label: 'Food', spent: 120, limit: 100),
      ),
    ));
    expect(find.textContaining('Over by'), findsOneWidget);
  });

  testWidgets('shows percentage under the limit', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: ProgressBarWithLabel(label: 'Food', spent: 40, limit: 100),
      ),
    ));
    expect(find.textContaining('40%'), findsOneWidget);
  });

  testWidgets('shows "Over by" caption at exactly the limit (100%)',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: ProgressBarWithLabel(label: 'Food', spent: 100, limit: 100),
      ),
    ));
    expect(find.textContaining('Over by'), findsOneWidget);
  });
}
