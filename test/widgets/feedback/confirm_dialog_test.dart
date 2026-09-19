import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/confirm_dialog.dart';

void main() {
  Future<bool?> open(WidgetTester tester, {required bool tapConfirm}) async {
    bool? result;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await showConfirmDialog(
              context,
              title: 'Delete category',
              message: 'Really delete?',
              confirmLabel: 'Delete',
              destructive: true,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Delete category'), findsOneWidget);
    expect(find.text('Really delete?'), findsOneWidget);
    await tester.tap(find.text(tapConfirm ? 'Delete' : 'Cancel'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('confirm returns true', (tester) async {
    expect(await open(tester, tapConfirm: true), isTrue);
  });

  testWidgets('cancel returns false', (tester) async {
    expect(await open(tester, tapConfirm: false), isFalse);
  });
}
