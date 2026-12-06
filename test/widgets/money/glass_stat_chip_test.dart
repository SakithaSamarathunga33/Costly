import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/glass_stat_chip.dart';

void main() {
  testWidgets('the label uses primary ink at 75%, not textSecondary',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: const Scaffold(
        body: GlassStatChip(
          icon: Symbols.arrow_downward_rounded,
          label: 'Income',
          amount: '+ Rs 100',
          tone: Colors.green,
        ),
      ),
    ));
    final colors = AppColors.dark();
    final style = tester.widget<Text>(find.text('Income')).style!;
    expect(style.color, colors.textPrimary.withValues(alpha: 0.75));
    expect(style.color, isNot(colors.textSecondary));
  });
}
