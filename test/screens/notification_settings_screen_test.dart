import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:expense_tracker/screens/notification_settings_screen.dart';
import 'package:expense_tracker/theme/app_theme.dart';

void main() {
  testWidgets('shows the two switches and no preview card or test button',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light, home: const NotificationSettingsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Enable daily reminder'), findsOneWidget);
    expect(find.text('Budget exceeded alerts'), findsOneWidget);
    expect(find.text('PREVIEW'), findsNothing);
    expect(find.text('Send test notification'), findsNothing);
  });
}
