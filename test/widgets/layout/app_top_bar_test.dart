import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/widgets/feedback/tappable.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/layout/app_top_bar.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('standard variant shows back button and title', (tester) async {
    var backed = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        appBar: AppTopBar.standard(
            title: 'Edit Profile', onBack: () => backed = true),
      ),
    ));
    expect(find.text('Edit Profile'), findsOneWidget);
    await tester.tap(find.byIcon(Symbols.arrow_back_rounded));
    expect(backed, isTrue);
  });

  testWidgets('back button is at least 44dp and announces itself',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(appBar: AppTopBar.standard(title: 'Budget')),
    ));
    final target = tester.getSize(find
        .ancestor(
            of: find.byIcon(Symbols.arrow_back_rounded),
            matching: find.byType(Tappable))
        .first);
    expect(target.width, greaterThanOrEqualTo(44));
    expect(target.height, greaterThanOrEqualTo(44));
    expect(find.bySemanticsLabel(RegExp('Back')), findsOneWidget);
    semantics.dispose();
  });
}
