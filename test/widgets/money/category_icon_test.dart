import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/category_icon.dart';

void main() {
  testWidgets('renders the given icon', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: CategoryIcon(icon: Icons.fastfood, color: Colors.orange),
      ),
    ));
    expect(find.byIcon(Icons.fastfood), findsOneWidget);
  });
}
