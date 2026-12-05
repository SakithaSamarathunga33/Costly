import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/shops.dart';
import 'package:expense_tracker/widgets/money/shop_logo.dart';
import 'package:expense_tracker/widgets/transactions/shop_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Shop? picked;
  var calls = 0;

  Future<void> pump(WidgetTester tester, {Shop? selected}) async {
    picked = null;
    calls = 0;
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: ShopStrip(
          selected: selected,
          onSelected: (s) {
            picked = s;
            calls++;
          },
        ),
      ),
    ));
  }

  testWidgets('shows the quick shops and More', (tester) async {
    await pump(tester);
    expect(find.byType(ShopLogo), findsNWidgets(kQuickShops.length));
    expect(find.text('Keells'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);
  });

  testWidgets('a tap picks the shop; tapping the picked one clears it',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Keells'));
    expect(picked?.key, 'keells');

    await pump(tester, selected: shopByKey('keells'));
    await tester.tap(find.text('Keells'));
    expect(calls, 1);
    expect(picked, isNull, reason: 'cleared');
  });

  testWidgets('a picked shop outside the quick list leads the row',
      (tester) async {
    await pump(tester, selected: shopByKey('abans'));
    final first = tester.getTopLeft(find.text('Abans')).dx;
    expect(first, lessThan(tester.getTopLeft(find.text('Keells')).dx));
  });

  testWidgets('More opens every shop, grouped and searchable', (tester) async {
    await pump(tester);
    // More ends the sideways row, past the edge of a phone screen.
    await tester.ensureVisible(find.text('More'));
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('All shops'), findsOneWidget);
    expect(find.text(ShopGroup.groceries.label), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'abans');
    await tester.pumpAndSettle();
    expect(find.text('Abans'), findsOneWidget);
    expect(find.text(ShopGroup.groceries.label), findsNothing);

    await tester.tap(find.text('Abans'));
    await tester.pumpAndSettle();
    expect(picked?.key, 'abans');
    expect(find.text('All shops'), findsNothing, reason: 'sheet closed');
  });

  testWidgets('at 2x text names wrap to two lines without overflow',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: MediaQuery(
        data: const MediaQueryData(
            size: Size(390, 900), textScaler: TextScaler.linear(2)),
        child: Scaffold(body: ShopStrip(selected: null, onSelected: (_) {})),
      ),
    ));
    expect(tester.takeException(), isNull);
    final name = tester.widget<Text>(find.text('Uber Eats'));
    expect(name.maxLines, 2);
  });
}
