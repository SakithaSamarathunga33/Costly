import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:expense_tracker/screens/notification_settings_screen.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/app_switch.dart';
import 'package:expense_tracker/widgets/layout/aurora_backdrop.dart';

void main() {
  testWidgets('shows the alerts and a sample, with no test button',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light, home: const NotificationSettingsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Daily reminder'), findsOneWidget);
    expect(find.text('Budget alerts'), findsOneWidget);
    // The sample uses the words the notification really sends.
    expect(find.text('Budget warning'), findsOneWidget);
    expect(
        find.text("You've used 80% of your monthly budget."), findsOneWidget);
    expect(find.text('Send test notification'), findsNothing);
  });

  testWidgets('sits on the aurora with every switch in one card',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark, home: const NotificationSettingsScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(AuroraHero), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    // One card, no group captions.
    expect(find.text('DAILY REMINDER'), findsNothing);
    expect(find.text('ALERTS'), findsNothing);
    expect(find.byType(AppSwitch), findsNWidgets(3));
  });
}
