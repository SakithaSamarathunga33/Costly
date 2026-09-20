import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/top_toast.dart';

void main() {
  testWidgets('toast is green for success and theme danger for errors', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: Column(children: [
            TextButton(onPressed: () => showTopToast(context, 'Saved ok'), child: const Text('ok')),
            TextButton(onPressed: () => showTopToast(context, 'Boom', isError: true), child: const Text('err')),
          ]),
        ),
      ),
    ));
    final colors = AppColors.light();

    await tester.tap(find.text('ok'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Saved ok'), findsOneWidget);
    var box = tester.widget<Container>(find.ancestor(of: find.text('Saved ok'), matching: find.byType(Container)).first);
    expect((box.decoration as BoxDecoration).color, const Color(0xFF16A34A));

    await tester.tap(find.text('err'));
    await tester.pump(const Duration(milliseconds: 400));
    box = tester.widget<Container>(find.ancestor(of: find.text('Boom'), matching: find.byType(Container)).first);
    expect((box.decoration as BoxDecoration).color, colors.danger);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 400));
  });
}
