import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/glass_bottom_nav.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('active tab shows its label, inactive tabs are icon-only',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(body: Stack(children: [GlassBottomNav(currentIndex: 0)])),
    ));
    await tester.pumpAndSettle();

    // Active tab (Home, index 0) carries the label inside the gradient pill.
    expect(find.text('Home'), findsOneWidget);
    expect(find.byIcon(Symbols.home_rounded), findsOneWidget);

    // The other four are icon-only targets.
    for (final label in ['Activity', 'Analytics', 'Goals', 'Profile']) {
      expect(find.text(label), findsNothing);
    }
    expect(find.byIcon(Symbols.receipt_long_rounded), findsOneWidget);
    expect(find.byIcon(Symbols.pie_chart_rounded), findsOneWidget);
    expect(find.byIcon(Symbols.target_rounded), findsOneWidget);
    expect(find.byIcon(Symbols.person_rounded), findsOneWidget);
  });
}
