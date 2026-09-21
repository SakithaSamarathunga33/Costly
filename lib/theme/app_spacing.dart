import 'package:flutter/material.dart';

class AppSpacing {
  AppSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;
}

class AppRadius {
  AppRadius._();
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 28;
  static const double full = 999;
}

class AppShadows {
  AppShadows._();

  static List<BoxShadow> card(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return [
        BoxShadow(
          color: const Color(0xFF000000).withValues(alpha: 0.30),
          blurRadius: 20,
          offset: const Offset(0, 4),
        ),
      ];
    }
    return [
      BoxShadow(
        color: const Color(0xFF1E1B26).withValues(alpha: 0.08),
        blurRadius: 24,
        offset: const Offset(0, 6),
      ),
      BoxShadow(
        color: const Color(0xFF1E1B26).withValues(alpha: 0.04),
        blurRadius: 6,
        offset: const Offset(0, 2),
      ),
    ];
  }

  static List<BoxShadow> floating(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return [
        BoxShadow(
          color: const Color(0xFF000000).withValues(alpha: 0.45),
          blurRadius: 32,
          offset: const Offset(0, 8),
        ),
      ];
    }
    return [
      BoxShadow(
        color: const Color(0xFF1E1B26).withValues(alpha: 0.14),
        blurRadius: 28,
        offset: const Offset(0, 8),
      ),
      BoxShadow(
        color: const Color(0xFF1E1B26).withValues(alpha: 0.06),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ];
  }

  /// Primary-tinted glow shadow — used on the hero card.
  static List<BoxShadow> glow(Color glowColor) => [
        BoxShadow(
          color: glowColor,
          blurRadius: 40,
          spreadRadius: -4,
          offset: const Offset(0, 12),
        ),
      ];

  /// Elevated shadow for modals/sheets.
  static List<BoxShadow> elevated(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return [
        BoxShadow(
          color: const Color(0xFF000000).withValues(alpha: 0.55),
          blurRadius: 48,
          offset: const Offset(0, 16),
        ),
      ];
    }
    return [
      BoxShadow(
        color: const Color(0xFF1E1B26).withValues(alpha: 0.18),
        blurRadius: 48,
        offset: const Offset(0, 16),
      ),
    ];
  }
}
