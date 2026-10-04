import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/custom_colour_sheet.dart';

void main() {
  Future<int? Function()> open(WidgetTester tester) async {
    int? result;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await showCustomColourSheet(context,
                initial: 0xFFFB923C, icon: Symbols.coffee_rounded),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return () => result;
  }

  Future<void> tapAt(WidgetTester tester, Key key, double fx, double fy) async {
    final r = tester.getRect(find.byKey(key));
    await tester.tapAt(Offset(r.left + r.width * fx, r.top + r.height * fy));
    await tester.pump();
  }

  testWidgets('the hue bar sets the hue and Use colour returns it',
      (tester) async {
    final result = await open(tester);
    await tapAt(tester, const ValueKey('hue-bar'), 2 / 3, 0.5);
    await tester.tap(find.text('Use colour'));
    await tester.pumpAndSettle();
    expect(HSVColor.fromColor(Color(result()!)).hue, closeTo(240, 4));
  });

  testWidgets('the shade box sets colour and brightness', (tester) async {
    final result = await open(tester);
    await tapAt(tester, const ValueKey('shade-box'), 0.25, 0.75);
    await tester.tap(find.text('Use colour'));
    await tester.pumpAndSettle();
    final hsv = HSVColor.fromColor(Color(result()!));
    expect(hsv.saturation, closeTo(0.25, 0.03));
    expect(hsv.value, closeTo(0.25, 0.03));
  });

  testWidgets('closing without Use colour returns nothing', (tester) async {
    final result = await open(tester);
    await tapAt(tester, const ValueKey('hue-bar'), 0.5, 0.5);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(result(), isNull);
  });
}
