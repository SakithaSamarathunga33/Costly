import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/app_animations.dart';
import 'package:expense_tracker/widgets/first_run_checklist.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/inputs/app_text_field.dart';
import 'package:expense_tracker/widgets/layout/sheet_screen.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';

Widget _host(Widget child, {bool reduceMotion = false}) => MaterialApp(
      theme: AppTheme.light,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: c!,
      ),
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('AppTextField is named by its label and exposes error text',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(const AppTextField(
      label: 'Email',
      hint: 'name@example.com',
      errorText: 'Enter a valid email address',
      autofillHints: [AutofillHints.email],
    )));
    // One name, not the label read twice.
    expect(find.bySemanticsLabel(RegExp('Email')), findsOneWidget);
    expect(find.text('Enter a valid email address'), findsOneWidget);
    // The error carries an icon, not just colour.
    expect(find.byIcon(Symbols.error_rounded), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).autofillHints,
        [AutofillHints.email]);
    handle.dispose();
  });

  testWidgets('AppTextField hint uses the AA placeholder token',
      (tester) async {
    await tester.pumpWidget(
        _host(const AppTextField(label: 'Title', hint: 'Optional')));
    final decoration =
        tester.widget<TextField>(find.byType(TextField)).decoration!;
    expect(decoration.hintStyle!.color, AppColors.light().placeholder);
    expect(decoration.hintStyle!.color, isNot(AppColors.light().textDisabled));
  });

  testWidgets('hardware keys edit the amount; the decimal key is named',
      (tester) async {
    final handle = tester.ensureSemantics();
    final controller = TextEditingController();
    var submitted = false;
    await tester.pumpWidget(_host(Column(children: [
      AmountInput(
        controller: controller,
        currencySymbol: r'$',
        type: MoneyType.income,
        autofocus: true,
        onSubmit: () => submitted = true,
      ),
      AmountKeypad(controller: controller),
    ])));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyEvent(LogicalKeyboardKey.period);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit5);
    await tester.pump();
    expect(controller.text, '12.5');
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(controller.text, '12.');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(submitted, isTrue);

    expect(find.bySemanticsLabel('decimal point'), findsOneWidget);
    // Names the type and reads the figure back.
    final node = tester.getSemantics(find.byType(AmountInput));
    expect(node.label, 'Income amount');
    expect(node.value, contains('12'));
    handle.dispose();
  });

  testWidgets('SheetScreen names its route and Escape closes it',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const SheetScreen(
                  title: 'Add expense', child: Text('body')))),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('body'), findsOneWidget);
    expect(find.bySemanticsLabel('Add expense'), findsWidgets);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('body'), findsNothing);
    handle.dispose();
  });

  testWidgets('entrance animations collapse under reduced motion',
      (tester) async {
    await tester.pumpWidget(_host(
      const StaggeredColumn(children: [Text('a'), Text('b')]),
      reduceMotion: true,
    ));
    // Fully visible on the first frame: no FadeTransition in the tree.
    expect(
        find.descendant(
            of: find.byType(StaggeredColumn),
            matching: find.byType(FadeTransition)),
        findsNothing);
    expect(find.text('b'), findsOneWidget);

    await tester.pumpWidget(_host(
      const ScreenEntrance(child: Text('c')),
      reduceMotion: true,
    ));
    expect(
        find.descendant(
            of: find.byType(ScreenEntrance),
            matching: find.byType(FadeTransition)),
        findsNothing);

    // Control: with motion on, the same widget does animate.
    await tester.pumpWidget(_host(const ScreenEntrance(child: Text('c'))));
    expect(
        find.descendant(
            of: find.byType(ScreenEntrance),
            matching: find.byType(FadeTransition)),
        findsOneWidget);
  });

  group('FirstRunChecklist', () {
    Widget checklist({
      bool tx = false,
      bool budget = false,
      bool currency = false,
      List<String>? log,
    }) =>
        _host(FirstRunChecklist(
          hasTransaction: tx,
          hasBudget: budget,
          hasCurrency: currency,
          onAddTransaction: () => log?.add('tx'),
          onSetBudget: () => log?.add('budget'),
          onPickCurrency: () => log?.add('currency'),
        ));

    testWidgets('shows steps, routes taps, and remembers dismissal',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final log = <String>[];
      await tester.pumpWidget(checklist(tx: true, log: log));
      await tester.pumpAndSettle();
      expect(find.text('Get started'), findsOneWidget);
      expect(find.text('1 of 3 done'), findsOneWidget);

      await tester.tap(find.text('Set a monthly budget'));
      // A finished step does nothing.
      await tester.tap(find.text('Add your first transaction'));
      await tester.pump();
      expect(log, ['budget']);

      await tester.tap(find.bySemanticsLabel('Dismiss checklist'));
      await tester.pumpAndSettle();
      expect(find.text('Get started'), findsNothing);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(kFirstRunChecklistDismissedKey), isTrue);

      // A fresh mount stays hidden.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(checklist());
      await tester.pumpAndSettle();
      expect(find.text('Get started'), findsNothing);
    });

    testWidgets('hides itself once every step is done', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester
          .pumpWidget(checklist(tx: true, budget: true, currency: true));
      await tester.pumpAndSettle();
      expect(find.text('Get started'), findsNothing);
    });
  });
}
