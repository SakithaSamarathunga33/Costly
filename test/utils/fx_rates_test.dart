import 'package:expense_tracker/utils/fx_rates.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('convertAtRate', () {
    test('multiplies and rounds to the cent', () {
      expect(convertAtRate(5.00, 300), 1500.0);
      expect(convertAtRate(0.89, 299.85), 266.87);
    });

    test('is null when the result is under a cent or past the keypad', () {
      expect(convertAtRate(1, 0.001), isNull);
      expect(convertAtRate(1e7, 1e3), isNull);
      expect(convertAtRate(999999999.99, 1), 999999999.99);
    });
  });

  group('parseRate', () {
    test('reads a positive number', () {
      expect(parseRate('300'), 300);
      expect(parseRate(' 299.85 '), 299.85);
      expect(parseRate('0.0033'), 0.0033);
      expect(parseRate('1,234.5'), 1234.5);
      // A comma-decimal keyboard: one comma and no point is the decimal.
      expect(parseRate('0,0033'), 0.0033);
      expect(parseRate('300,5'), 300.5);
    });

    test('refuses empty, zero, negative, junk and absurd rates', () {
      for (final s in ['', '0', '-3', 'abc', '1e9', 'NaN']) {
        expect(parseRate(s), isNull, reason: s);
      }
    });
  });

  group('FxRates', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('remembers a rate per currency pair', () async {
      expect(await FxRates.load('USD', 'LKR'), isNull);
      await FxRates.save('USD', 'LKR', 301.5);
      expect(await FxRates.load('USD', 'LKR'), 301.5);
      expect(await FxRates.load('EUR', 'LKR'), isNull);
      expect(await FxRates.load('USD', 'INR'), isNull);
    });
  });
}
