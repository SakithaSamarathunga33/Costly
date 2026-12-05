import 'dart:io';
import 'dart:math' as math;

import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/shops.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:expense_tracker/widgets/money/shop_logo.dart';
import 'package:expense_tracker/widgets/money/transaction_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

Widget _host(Widget child) => MaterialApp(
    theme: AppTheme.light, home: Scaffold(body: Center(child: child)));

void main() {
  group('shopTileLabel', () {
    test('short names whole, longer ones as up to two initials', () {
      expect(shopTileLabel(shopByKey('kfc')!), 'KFC');
      expect(shopTileLabel(shopByKey('ceb')!), 'CEB');
      expect(shopTileLabel(shopByKey('keells')!), 'K');
      expect(shopTileLabel(shopByKey('cargills')!), 'CF');
      expect(shopTileLabel(shopByKey('slt_mobitel')!), 'SM');
    });
  });

  group('shopForTitle', () {
    test('matches like shopForText and caches the answer', () {
      expect(shopForTitle('Keells')?.key, 'keells');
      expect(shopForTitle('Keells'), same(shopForTitle('Keells')));
      expect(shopForTitle('Coffee with Amal'), isNull);
    });
  });

  testWidgets('outside the GitHub build a shop shows its name tile',
      (tester) async {
    await tester.pumpWidget(_host(ShopLogo(shop: shopByKey('keells')!)));
    expect(find.text('K'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  group('TransactionTile', () {
    Widget tile(String title, MoneyType type) => _host(TransactionTile(
          title: title,
          subtitle: 'Food · 9:00 AM',
          amount: 1200,
          type: type,
          icon: Symbols.restaurant_rounded,
          iconColor: Colors.orange,
        ));

    testWidgets('a row titled after a shop shows the shop', (tester) async {
      await tester.pumpWidget(tile('Keells', MoneyType.expense));
      expect(find.byType(ShopLogo), findsOneWidget);
    });

    testWidgets('other rows and transfers keep the category icon',
        (tester) async {
      await tester.pumpWidget(tile('Lunch', MoneyType.expense));
      expect(find.byType(ShopLogo), findsNothing);
      await tester.pumpWidget(tile('Keells', MoneyType.transfer));
      expect(find.byType(ShopLogo), findsNothing);
    });
  });

  test('every name tile is readable: ink at 4.5:1 or better', () {
    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
    }

    for (final s in kShops) {
      final brand = Color(s.color);
      expect(ratio(shopTileInk(brand), brand), greaterThanOrEqualTo(4.5),
          reason: s.key);
    }
  });

  test('every listed logo has its file', () {
    for (final key in kShopLogos) {
      expect(File('assets/images/shops/$key.png').existsSync(), isTrue,
          reason: key);
    }
  });
}
