import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// [text] cut to at most [places] digits after the point ("12.345" -> "12.34").
String limitDecimals(String text, {int places = 2}) {
  final dot = text.indexOf('.');
  if (dot == -1 || text.length - dot - 1 <= places) return text;
  return text.substring(0, dot + 1 + places);
}

/// A controller for a money field that never holds more than two decimals,
/// whether typed, pasted or set. (`AppTextField` takes no input formatters.)
TextEditingController moneyController([String text = '']) {
  final c = TextEditingController(text: text);
  c.addListener(() {
    final limited = limitDecimals(c.text);
    if (limited == c.text) return;
    c.value = TextEditingValue(
      text: limited,
      selection: TextSelection.collapsed(
          offset: math.min(c.selection.baseOffset, limited.length)),
    );
  });
  return c;
}

/// [v] rounded to whole cents.
double toCents(double v) => (v * 100).round() / 100;
