import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'money_text.dart';

enum FinancialAmountSize {
  /// Hero balance: code 15 · integer 46 · decimals 22.
  hero,

  /// Amount being typed in the add sheet: 18 · 58 · 26.
  sheet,

  /// Card total: 12 · 22 · 14.
  card,

  /// Mid-size figure inside a ring or summary: 13 · 32 · 18.
  ring,
}

/// The one way the app draws a large money figure.
///
/// Currency code, integer part and decimals are three runs on a shared
/// baseline: the code and the decimals sit smaller and dimmer so the integer
/// reads as the number. Tabular figures and negative tracking come from
/// [AppTypography]; the whole thing shrinks with `FittedBox` rather than
/// wrapping when the text scale goes up.
class FinancialAmount extends StatelessWidget {
  const FinancialAmount({
    super.key,
    required this.amount,
    required this.currency,
    this.size = FinancialAmountSize.hero,
    this.color,
    this.mutedColor,
    this.sign,
    this.showDecimals = true,
    this.alignment = MainAxisAlignment.start,
  });

  final double amount;
  final String currency;
  final FinancialAmountSize size;

  /// Colour of the integer run. Defaults to the foreground colour.
  final Color? color;

  /// Colour of the code and decimal runs. Defaults to [color] at 55–72%.
  final Color? mutedColor;

  /// '+', '−' or null. Drawn ahead of the currency code.
  final String? sign;
  final bool showDecimals;
  final MainAxisAlignment alignment;

  (double, double, double) get _sizes => switch (size) {
        FinancialAmountSize.hero => (15, 46, 22),
        FinancialAmountSize.sheet => (18, 58, 26),
        FinancialAmountSize.card => (12, 22, 14),
        FinancialAmountSize.ring => (13, 32, 18),
      };

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (codeSize, intSize, decSize) = _sizes;
    final main = color ?? colors.textPrimary;
    final muted = mutedColor ?? main.withValues(alpha: 0.55);

    // Whole cents first, so 12.999 is 13.00 (not "12.100") and a figure
    // without decimals rounds like every other total (30,589.50 → 30,590).
    final allCents = (amount.abs() * 100).round();
    final whole = AppMoneyFormat.grouped(
        showDecimals ? allCents ~/ 100 : amount.abs().round());
    final cents = (allCents % 100).toString().padLeft(2, '0');

    TextStyle g(double s, FontWeight w, Color c, double tracking) => TextStyle(
          fontFamily: AppTypography.headingFamily,
          fontSize: s,
          fontWeight: w,
          color: c,
          height: 1,
          letterSpacing: tracking,
          fontFeatures: AppTypography.tabular,
        );

    return Semantics(
      label: '${sign == '+' ? 'plus ' : sign == '−' ? 'minus ' : ''}'
          '$currency $whole${showDecimals ? '.$cents' : ''}',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment == MainAxisAlignment.center
            ? Alignment.center
            : Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: alignment,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('${sign ?? ''}$currency',
                style: g(codeSize, FontWeight.w500, muted, 0)),
            const SizedBox(width: 6),
            Text(whole,
                style: g(intSize, FontWeight.w600, main, intSize * -0.035)),
            if (showDecimals) ...[
              const SizedBox(width: 2),
              Text('.$cents', style: g(decSize, FontWeight.w500, muted, 0)),
            ],
          ],
        ),
      ),
    );
  }
}
