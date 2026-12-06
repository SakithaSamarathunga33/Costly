import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/layout/app_bottom_sheet.dart';

void main() {
  testWidgets('shows title, body and action; returns popped value',
      (tester) async {
    String? result;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await showAppBottomSheet<String>(
              context,
              title: 'Sheet title',
              subtitle: 'Sheet subtitle',
              child: const Text('body text'),
              action: Builder(
                builder: (ctx) => TextButton(
                  onPressed: () => Navigator.of(ctx).pop('done'),
                  child: const Text('go'),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Sheet title'), findsOneWidget);
    expect(find.text('Sheet subtitle'), findsOneWidget);
    expect(find.text('body text'), findsOneWidget);
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(result, 'done');
  });

  testWidgets('the sheet title is a heading for screen readers',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showAppBottomSheet<void>(context,
                title: 'Sheet title', child: const Text('body')),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.text('Sheet title')),
        isSemantics(isHeader: true));
    handle.dispose();
  });
}
