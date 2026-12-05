import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/progress/app_progress_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the fill is as tall as the bar and as wide as the value',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: Center(
          child: SizedBox(
            width: 200,
            child: AppProgressBar(value: 0.5, color: Colors.purple, height: 6),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final fill = tester.getSize(find.byType(DecoratedBox).last);
    expect(fill.height, 6, reason: 'a 0px-tall fill is invisible');
    expect(fill.width, closeTo(100, 0.5));
  });
}
