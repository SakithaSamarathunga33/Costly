import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/transactions/split_delete_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late SplitDeleteChoice? picked;
  late bool answered;

  Future<void> open(WidgetTester tester) async {
    answered = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              picked = await showSplitDeleteChoice(context, parts: 3);
              answered = true;
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('offers this part or the whole bill', (tester) async {
    await open(tester);
    expect(find.text('This part'), findsOneWidget);
    expect(find.text('Whole bill (3 parts)'), findsOneWidget);
  });

  testWidgets('this part', (tester) async {
    await open(tester);
    await tester.tap(find.text('This part'));
    await tester.pumpAndSettle();
    expect(answered, isTrue);
    expect(picked, SplitDeleteChoice.part);
  });

  testWidgets('whole bill', (tester) async {
    await open(tester);
    await tester.tap(find.text('Whole bill (3 parts)'));
    await tester.pumpAndSettle();
    expect(picked, SplitDeleteChoice.bill);
  });

  testWidgets('cancel deletes nothing', (tester) async {
    await open(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(answered, isTrue);
    expect(picked, isNull);
  });
}
