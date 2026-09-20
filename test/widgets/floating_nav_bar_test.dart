import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/floating_nav_bar.dart';

void main() {
  testWidgets('active tab shows filled icon and label; inactive tabs show outline icon only', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(body: Stack(children: [FloatingNavBar(currentIndex: 0)])),
    ));
    // Active tab (Home, index 0): label visible, filled icon.
    expect(find.text('Home'), findsOneWidget);
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    // Inactive tabs: outline icon present, no label text (spec §9.2: "Inactive: outline icon only").
    expect(find.text('History'), findsNothing);
    expect(find.text('Stats'), findsNothing);
    expect(find.text('You'), findsNothing);
    expect(find.byIcon(Icons.receipt_long_outlined), findsOneWidget);
    expect(find.byIcon(Icons.insert_chart_outlined_rounded), findsOneWidget);
    expect(find.byIcon(Icons.person_outline_rounded), findsOneWidget);
  });
}
