import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/tag_input_field.dart';

class _Host extends StatefulWidget {
  const _Host();
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  List<String> tags = [];
  @override
  Widget build(BuildContext context) =>
      TagInputField(tags: tags, onChanged: (t) => setState(() => tags = t));
}

void main() {
  Future<void> pump(WidgetTester tester) => tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(body: _Host()),
      ));

  testWidgets('submit adds a lowercase tag, duplicates are ignored',
      (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'Food');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('#food'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'food');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('#food'), findsOneWidget);
  });

  testWidgets('trailing comma adds a tag and tapping a chip removes it',
      (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'rent,');
    await tester.pump();
    expect(find.text('#rent'), findsOneWidget);
    await tester.tap(find.text('#rent'));
    await tester.pump();
    expect(find.text('#rent'), findsNothing);
  });
}
