import 'package:flutter/material.dart';
import 'app_colors.dart';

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

  /// Screen gutter (20) and the inset lists use inside it (24).
  static const double gutter = 20;
  static const double listInset = 24;
}

class AppRadius {
  AppRadius._();

  /// Chips, keypad keys, segmented-control thumbs.
  static const double sm = 12;

  /// Inputs, tiles, tinted squircles.
  static const double md = 18;

  /// Cards.
  static const double lg = 22;

  /// Hero cards.
  static const double xl = 28;

  /// Modal sheets (top corners).
  static const double sheet = 32;

  /// Full-height pill of the glass nav bar.
  static const double nav = 33;

  /// Phone-scale buttons.
  static const double button = 16;

  static const double full = 999;
}

/// Named motion tokens. Curves are never linear.
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration smooth = Duration(milliseconds: 350);
  static const Duration premium = Duration(milliseconds: 500);
  static const Duration cinematic = Duration(milliseconds: 900);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve morph = Curves.easeInOutCubic;
  static const Curve entrance = Curves.easeOutQuart;

  /// Collapses every duration to zero when the OS asks for reduced motion.
  static Duration of(BuildContext context, Duration d) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;
}

class AppShadows {
  AppShadows._();

  /// Dark cards carry a 1px border instead of a shadow; light cards get a
  /// lavender-tinted `0 10 30 -18`.
  static List<BoxShadow> card(AppColors c) => c.isDark
      ? const []
      : [
          BoxShadow(
            color: c.primary.withValues(alpha: 0.40),
            blurRadius: 30,
            spreadRadius: -18,
            offset: const Offset(0, 10),
          ),
        ];

  /// Hero card / FAB glow: `0 24 48 -20` at primary 70% (dark) or 40% (light).
  static List<BoxShadow> hero(AppColors c) => [
        BoxShadow(
          color: c.cardGlow,
          blurRadius: 48,
          spreadRadius: -20,
          offset: const Offset(0, 24),
        ),
      ];

  /// Smaller version of [hero] for pills and 54–60px buttons.
  static List<BoxShadow> glow(Color glowColor) => [
        BoxShadow(
          color: glowColor,
          blurRadius: 24,
          spreadRadius: -6,
          offset: const Offset(0, 8),
        ),
      ];

  /// Floating surfaces (nav bar): `0 20 40 -12`.
  static List<BoxShadow> floating(AppColors c) => [
        BoxShadow(
          color: c.isDark
              ? const Color(0xFF000000).withValues(alpha: 0.45)
              : c.primary.withValues(alpha: 0.35),
          blurRadius: 40,
          spreadRadius: -12,
          offset: const Offset(0, 20),
        ),
      ];

  /// Modal sheets rising over blurred content.
  static List<BoxShadow> elevated(AppColors c) => [
        BoxShadow(
          color: c.isDark
              ? const Color(0xFF000000).withValues(alpha: 0.60)
              : c.primary.withValues(alpha: 0.30),
          blurRadius: 50,
          spreadRadius: -20,
          offset: const Offset(0, -20),
        ),
      ];
}
