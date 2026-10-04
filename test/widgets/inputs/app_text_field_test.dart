import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/app_text_field.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('shows label and error text', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
          body: AppTextField(label: 'Email', errorText: 'Required')),
    ));
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Required'), findsOneWidget);
  });

  testWidgets('obscure toggle flips visibility icon', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
          body: AppTextField(
              label: 'Password', obscureText: true, showObscureToggle: true)),
    ));
    expect(find.byIcon(Symbols.visibility_off_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Symbols.visibility_off_rounded));
    await tester.pump();
    expect(find.byIcon(Symbols.visibility_rounded), findsOneWidget);
  });
}
