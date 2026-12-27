import 'package:expense_tracker/utils/constants.dart';
import 'package:expense_tracker/utils/shops.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the shop list', () {
    test('keys are unique and every shop names a built-in category', () {
      final keys = kShops.map((s) => s.key).toList();
      expect(keys.toSet().length, keys.length);
      final categories = {for (final c in kExpenseCategories) c['name']};
      for (final s in kShops) {
        expect(categories, contains(s.category), reason: s.key);
        expect(s.keywords, isNotEmpty, reason: s.key);
      }
    });

    test('shopByKey finds a shop and refuses anything else', () {
      expect(shopByKey('keells')?.name, 'Keells');
      expect(shopByKey('EVIL'), isNull);
      expect(shopByKey(null), isNull);
      expect(shopByKey(42), isNull);
    });

    test('every group has a shop and shops come back grouped in order', () {
      final grouped = shopsByGroup();
      expect(grouped.keys.toList(), ShopGroup.values);
      for (final g in ShopGroup.values) {
        expect(grouped[g], isNotEmpty, reason: g.name);
      }
    });
  });

  group('shopForText', () {
    test('finds a shop in a bank alert or a typed title', () {
      expect(shopForText('PRCR  KEELLS SUPER - WELLAWATTE LK')?.key, 'keells');
      expect(shopForText('Cargills Food City Kandy')?.key, 'cargills');
      expect(shopForText('pickme ride')?.key, 'pickme');
      expect(shopForText('NETFLIX.COM')?.key, 'netflix');
    });

    test('matches whole words only', () {
      expect(shopForText('SPARE PARTS LANKA'), isNull, reason: 'not SPAR');
      expect(shopForText('SPAR WATTALA')?.key, 'spar');
    });

    test('the more specific name wins', () {
      expect(shopForText('UBER EATS LK')?.key, 'uber_eats');
      expect(shopForText('UBER TRIP')?.key, 'uber');
    });

    test('Google, ChatGPT and Claude as card alerts write them', () {
      String? key(String t) => shopForText(t)?.key;
      expect(key('GOOGLE *Google One g.co/helppay'), 'google');
      expect(key('GOOGLE*CLOUD'), 'google');
      expect(key('GOOGLEPLAY'), 'google');
      expect(key('OPENAI *CHATGPT SUBSCR'), 'chatgpt');
      expect(key('OpenAI'), 'chatgpt');
      expect(key('ANTHROPIC* CLAUDE SUB'), 'claude');
      expect(key('CLAUDE.AI SUBSCRIPTION'), 'claude');
      // Google bills YouTube, but the row is YouTube's.
      expect(key('GOOGLE *YouTubePremium'), 'youtube');
      expect(key('GOOGLE *YouTube Music'), 'youtube');
    });

    test('a picked shop is found again by its own name', () {
      for (final s in kShops) {
        expect(shopForText(s.name)?.key, s.key);
      }
    });

    test('nothing for unknown text or empty input', () {
      expect(shopForText('CARAVAN FRESH'), isNull);
      expect(shopForText(''), isNull);
    });
  });

  group('review fixes', () {
    test('common phrases are not shops', () {
      expect(shopForText('Pick me up from airport'), isNull);
      expect(shopForText('No limit fun'), isNull);
      expect(shopForText('CPC fuel'), isNull);
    });

    test('shopNamed matches a whole title only, any case', () {
      expect(shopNamed('keells')?.key, 'keells');
      expect(shopNamed('Lunch at KFC'), isNull);
    });

    test('shopMatchesQuery searches names and keywords', () {
      bool m(String key, String q) => shopMatchesQuery(shopByKey(key)!, q);
      expect(m('slt_mobitel', 'mobitel'), isTrue);
      expect(m('cargills', 'food city'), isTrue);
      expect(m('ceb', 'electricity'), isTrue);
      expect(m('keells', 'netflix'), isFalse);
    });
  });
}
