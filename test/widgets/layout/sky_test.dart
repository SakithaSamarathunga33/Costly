import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/layout/moon_disc.dart';
import 'package:expense_tracker/widgets/layout/moonrise.dart';
import 'package:expense_tracker/widgets/layout/sky_marks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The sky's drawings take figures straight from money, so odd ones (no
/// debt, overpaid, 0 / 0, no payments) must draw, not throw.
void main() {
  Future<void> show(WidgetTester tester, Widget child,
      {ThemeData? theme}) async {
    await tester.pumpWidget(MaterialApp(
        theme: theme ?? AppTheme.dark,
        home: Scaffold(body: SizedBox(width: 390, height: 300, child: child))));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  testWidgets('moon discs draw any share, in both themes', (tester) async {
    for (final theme in [AppTheme.dark, AppTheme.light]) {
      for (final lit in [-1.0, 0.0, 0.3, 0.5, 1.0, 7.0, double.nan]) {
        await show(tester,
            Center(child: MoonDisc(lit: lit, size: 24, waxing: lit > 0.4)),
            theme: theme);
      }
    }
  });

  testWidgets('the eclipse ring holds nothing, all and more', (tester) async {
    for (final paid in [0.0, 0.4, 1.0, 1.3]) {
      await show(tester, EclipseRing(paid: paid));
    }
  });

  testWidgets('the orbit draws from one payment to many', (tester) async {
    for (final n in [0, 1, 4, 40]) {
      await show(tester, PaymentOrbit(count: n, label: '28 Dec'));
    }
  });

  testWidgets('the moon rises once, and not under reduced motion',
      (tester) async {
    await show(tester, const Moonrise(width: 300));
    final settled = tester.getTopLeft(find.byType(MoonDisc)).dy;
    await tester.pumpWidget(const SizedBox());

    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Align(
                alignment: Alignment.topLeft, child: Moonrise(width: 300)))));
    await tester.pump();
    expect(tester.getTopLeft(find.byType(MoonDisc)).dy, settled);
  });
}
