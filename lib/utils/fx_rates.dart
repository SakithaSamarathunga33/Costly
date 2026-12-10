import 'package:shared_preferences/shared_preferences.dart';

/// Exchange rates the user typed in, for bank alerts charged in another
/// currency. Costly has no internet permission, so it never fetches one.
class FxRates {
  FxRates._();

  static String _key(String from, String to) => 'fx_rate_${from}_$to';

  /// What one [from] costs in [to], or null when the user never said.
  static Future<double?> load(String from, String to) async =>
      (await SharedPreferences.getInstance()).getDouble(_key(from, to));

  static Future<void> save(String from, String to, double rate) async =>
      (await SharedPreferences.getInstance()).setDouble(_key(from, to), rate);
}

/// A charge in [currency] that the add sheet shows in [home] at [rate].
class ForeignCharge {
  const ForeignCharge(
      {required this.currency,
      required this.amount,
      required this.home,
      this.rate});

  final String currency;
  final double amount;
  final String home;

  /// What one [currency] costs in [home]; null until the user says.
  final double? rate;

  ForeignCharge withRate(double r) =>
      ForeignCharge(currency: currency, amount: amount, home: home, rate: r);

  /// The charge in [home], or null without a rate or out of range.
  double? get converted => rate == null ? null : convertAtRate(amount, rate!);
}

/// The largest amount the keypad takes (nine digits) and so the largest a
/// conversion may give; far under what a backup accepts.
const double kMaxConverted = 999999999.99;

/// [amount] in the other currency at [rate], rounded to the cent; null when
/// that is under a cent or more than [kMaxConverted].
double? convertAtRate(double amount, double rate) {
  final v = (amount * rate * 100).round() / 100;
  return v < 0.01 || v > kMaxConverted ? null : v;
}

/// Rates outside this range are a typo, not a currency.
const double _kMaxRate = 1e6;

/// A typed rate, or null when it is not a usable one. One comma and no point
/// is a decimal comma ("0,0033" from a comma-decimal keyboard); otherwise
/// commas group thousands.
double? parseRate(String text) {
  final t = text.trim();
  final decimalComma = !t.contains('.') && ','.allMatches(t).length == 1;
  final v = double.tryParse(
      decimalComma ? t.replaceFirst(',', '.') : t.replaceAll(',', ''));
  if (v == null || !v.isFinite || v <= 0 || v > _kMaxRate) return null;
  return v;
}
