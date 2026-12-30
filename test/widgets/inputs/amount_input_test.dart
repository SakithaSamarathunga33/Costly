import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('keypad builds the amount and the card shows it grouped',
      (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          child: Column(children: [
            AmountInput(
                controller: controller,
                currencySymbol: 'Rs',
                type: MoneyType.income),
            AmountKeypad(controller: controller),
          ]),
        ),
      ),
    ));
    expect(
        find.descendant(of: find.byType(AmountInput), matching: find.text('0')),
        findsOneWidget);
    expect(find.text('.00'), findsOneWidget);
    for (final k in ['1', '2', '3', '4', '.', '5']) {
      await tester.tap(find.text(k));
    }
    await tester.pump();
    expect(controller.text, '1234.5');
    expect(find.text('1,234'), findsOneWidget);
    expect(find.text('.50'), findsOneWidget);
    await tester.tap(find.byIcon(Symbols.backspace_rounded));
    await tester.pump();
    expect(controller.text, '1234.');
  });

  testWidgets('keypad limits to two decimals and one dot', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: AmountKeypad(controller: controller)),
    ));
    for (final k in ['1', '.', '2', '5', '9', '.']) {
      await tester.tap(find.text(k));
    }
    expect(controller.text, '1.25');
  });

  test('display formats grouped whole and fractional values', () {
    expect(AmountInput.split(''), ('0', '.00'));
    expect(AmountInput.split('1850'), ('1,850', '.00'));
    // A typed fraction is padded to two places, as money always is.
    expect(AmountInput.split('1850.5'), ('1,850', '.50'));
    expect(AmountInput.display('1850'), '1,850');
  });

  Widget host(Widget child, {bool reduceMotion = false}) => MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      );

  Finder figureText(String text) =>
      find.descendant(of: find.byType(AmountInput), matching: find.text(text));

  test('apply says why a limit refused a key', () {
    final c = TextEditingController(text: '123456789');
    expect(AmountKeypad.apply(c, '1'), 'Up to 9 digits');
    c.text = '1.25';
    expect(AmountKeypad.apply(c, '9'), 'Up to 2 decimals');
    expect(AmountKeypad.apply(c, '.'), contains('decimal point'));
    expect(c.text, '1.25');
    expect(AmountKeypad.apply(c, 'back'), isNull);
    expect(c.text, '1.2');
  });

  testWidgets('the digit just typed rises into place, then the copy goes',
      (tester) async {
    final c = TextEditingController(text: '12');
    await tester.pumpWidget(host(Column(children: [
      AmountInput(controller: c, currencySymbol: 'Rs'),
      AmountKeypad(controller: c),
    ])));
    await tester.tap(find.text('3'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    // The whole figure stays one text; a copy of "3" rides over its slot.
    expect(figureText('123'), findsOneWidget);
    expect(figureText('3'), findsOneWidget);
    final rising = tester.widget<Opacity>(find
        .ancestor(of: figureText('3'), matching: find.byType(Opacity))
        .first);
    expect(rising.opacity, inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(figureText('3'), findsNothing);
    expect(figureText('123'), findsOneWidget);
  });

  testWidgets('a delete or reduced motion shows the figure still',
      (tester) async {
    final c = TextEditingController(text: '12');
    await tester.pumpWidget(host(
      Column(children: [
        AmountInput(controller: c, currencySymbol: 'Rs'),
        AmountKeypad(controller: c),
      ]),
      reduceMotion: true,
    ));
    await tester.tap(find.text('3'));
    await tester.pump();
    expect(figureText('3'), findsNothing);
    expect(figureText('123'), findsOneWidget);
  });

  testWidgets('decimals not typed yet are dimmer than the typed ones',
      (tester) async {
    final c = TextEditingController(text: '12.5');
    await tester
        .pumpWidget(host(AmountInput(controller: c, currencySymbol: 'Rs')));
    final cents = tester.widget<Text>(figureText('.50'));
    final spans = (cents.textSpan! as TextSpan).children!.cast<TextSpan>();
    expect(spans.map((s) => s.text), ['.5', '0']);
    expect(spans[1].style!.color!.a, lessThan(spans[0].style!.color!.a));
  });

  testWidgets('a refused key buzzes, shakes the figure and hands over why',
      (tester) async {
    final haptics = <String?>[];
    final announced = <String>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments as String?);
      }
      return null;
    });
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility, (message) async {
      final data = (message! as Map)['data'] as Map;
      if (data['message'] != null) announced.add(data['message'] as String);
      return null;
    });
    final c = TextEditingController(text: '1.25');
    final shake = ValueNotifier<int>(0);
    final reasons = <String>[];
    await tester.pumpWidget(host(Column(children: [
      AmountInput(controller: c, currencySymbol: 'Rs', shake: shake),
      AmountKeypad(
        controller: c,
        onRejected: (why) {
          reasons.add(why);
          shake.value++;
        },
      ),
    ])));
    await tester.tap(find.text('9'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    expect(c.text, '1.25');
    expect(reasons, ['Up to 2 decimals']);
    expect(haptics, contains('HapticFeedbackType.heavyImpact'));
    // The caller shows the reason, so the keypad does not also say it.
    expect(announced, isEmpty);
    double dx() => tester
        .widget<Transform>(find
            .descendant(
                of: find.byType(AmountInput), matching: find.byType(Transform))
            .first)
        .transform
        .getTranslation()
        .x;
    expect(dx(), isNot(0));
    await tester.pumpAndSettle();
    expect(dx(), 0);
  });

  testWidgets('a key shows its disc while held; long-press delete clears',
      (tester) async {
    final c = TextEditingController(text: '45');
    await tester.pumpWidget(host(AmountKeypad(controller: c)));
    AnimatedOpacity disc(String key) => tester.widget<AnimatedOpacity>(find
        .descendant(
            of: find.ancestor(
                of: find.text(key), matching: find.byType(InkWell)),
            matching: find.byType(AnimatedOpacity))
        .first);
    expect(disc('7').opacity, 0);
    final gesture = await tester.startGesture(tester.getCenter(find.text('7')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(disc('7').opacity, 1);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(disc('7').opacity, 0);
    expect(c.text, '457');

    await tester.longPress(find.byIcon(Symbols.backspace_rounded));
    expect(c.text, '');
  });

  testWidgets('without onRejected the keypad reads the refusal out',
      (tester) async {
    final announced = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility, (message) async {
      final data = (message! as Map)['data'] as Map;
      if (data['message'] != null) announced.add(data['message'] as String);
      return null;
    });
    final c = TextEditingController(text: '1.5');
    await tester.pumpWidget(host(AmountKeypad(controller: c)));
    await tester.tap(find.text('.'));
    expect(announced, ['The amount already has a decimal point']);
  });

  testWidgets('a quick tap on delete still paints the press', (tester) async {
    final c = TextEditingController(text: '45');
    await tester.pumpWidget(host(AmountKeypad(controller: c)));
    final gesture = await tester
        .startGesture(tester.getCenter(find.byIcon(Symbols.backspace_rounded)));
    await tester.pump();
    final disc = tester.widget<AnimatedOpacity>(find
        .descendant(
            of: find.ancestor(
                of: find.byIcon(Symbols.backspace_rounded),
                matching: find.byType(InkWell)),
            matching: find.byType(AnimatedOpacity))
        .first);
    expect(disc.opacity, 1);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(c.text, '4');
  });

  testWidgets('a digit typed over the starting 0 rolls too', (tester) async {
    final c = TextEditingController(text: '0');
    await tester.pumpWidget(host(Column(children: [
      AmountInput(controller: c, currencySymbol: 'Rs'),
      AmountKeypad(controller: c),
    ])));
    await tester.tap(find.text('5'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(figureText('5'), findsNWidgets(2));
    await tester.pumpAndSettle();
    expect(figureText('5'), findsOneWidget);
  });

  testWidgets('a key reached by keyboard shows its disc and a focus ring',
      (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic);
    final c = TextEditingController();
    await tester.pumpWidget(host(AmountKeypad(controller: c)));
    final key7 =
        find.ancestor(of: find.text('7'), matching: find.byType(InkWell));
    Iterable<BoxBorder?> rings() => tester
        .widgetList<Container>(
            find.descendant(of: key7, matching: find.byType(Container)))
        .map((w) => (w.decoration as BoxDecoration?)?.border)
        .where((b) => b != null);
    AnimatedOpacity disc() => tester.widget<AnimatedOpacity>(find
        .descendant(of: key7, matching: find.byType(AnimatedOpacity))
        .first);
    expect(rings(), isEmpty);
    expect(disc().opacity, 0);

    Focus.of(tester.element(find.text('7'))).requestFocus();
    await tester.pumpAndSettle();
    expect(rings(), isNotEmpty);
    expect(disc().opacity, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(c.text, '7');
  });

  testWidgets('rows keep 48dp; [rowGap] closes the space between them',
      (tester) async {
    final c = TextEditingController();
    await tester.pumpWidget(
        host(AmountKeypad(controller: c, keyHeight: 48, rowGap: 4)));
    expect(tester.getSize(find.byType(AmountKeypad)).height, 4 * 48 + 3 * 4);
  });

  testWidgets('a typed figure is full ink even if its parent never rebuilds',
      (tester) async {
    final c = TextEditingController();
    addTearDown(c.dispose);
    await tester
        .pumpWidget(host(AmountInput(controller: c, currencySymbol: 'Rs')));
    c.text = '35000';
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(AmountInput));
    final figure = tester.widget<Text>(find.text('35,000'));
    final span = (figure.textSpan! as TextSpan).children!.first as TextSpan;
    expect(span.style!.color, context.colors.textPrimary);
  });

  for (final error in [null, 'Enter an amount above 0']) {
    testWidgets(
        'the focus ring clears the currency and the decimals'
        '${error == null ? '' : ' with an error'}', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      // 9 digits also fill the width, so the figure has to shrink inside it.
      for (final amount in ['', '1234567.89']) {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AmountInput(
                    key: ValueKey(amount),
                    controller: TextEditingController(text: amount),
                    currencySymbol: 'Rs',
                    focusNode: focus,
                    errorText: error,
                  ),
                ]),
          ),
        ));
        focus.requestFocus();
        await tester.pumpAndSettle();
        final ring = tester.getRect(find.byWidgetPredicate((w) =>
            w is DecoratedBox &&
            w.position == DecorationPosition.foreground &&
            (w.decoration as BoxDecoration).border != null));
        expect(ring.width, tester.getSize(find.byType(AmountInput)).width);
        expect(ring.left, lessThan(tester.getRect(find.text('Rs')).left - 8));
        expect(
            ring.right,
            greaterThan(tester
                    .getRect(find.text(amount.isEmpty ? '.00' : '.89'))
                    .right +
                8));
      }
    });
  }
}
