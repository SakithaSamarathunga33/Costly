import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/savings_goal_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/providers/theme_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/screens/profile.dart';
import 'package:expense_tracker/theme/app_theme.dart';

import '../helpers_top_fade.dart';

class _NoDbProfile extends ProfileProvider {
  @override
  Future<void> initialize() async {}
}

List<SingleChildWidget> _providers() => [
      ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ChangeNotifierProvider<ProfileProvider>(create: (_) => _NoDbProfile()),
      ChangeNotifierProvider(create: (_) => TransactionProvider()),
      ChangeNotifierProvider(create: (_) => BudgetProvider()),
      ChangeNotifierProvider(create: (_) => SavingsGoalProvider()),
      ChangeNotifierProvider(create: (_) => SmsInboxProvider(supported: false)),
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('row titles stay whole at 2x text on a 360dp phone',
      (tester) async {
    tester.view.physicalSize = const Size(360, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: _providers(),
      child: MaterialApp(
        theme: AppTheme.light,
        home: const ProfileScreen(),
        builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 2, maxScaleFactor: 2, child: child!),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    // Rows that carry a trailing value used to give the title half the width.
    for (final title in ['Appearance', 'Currency', 'App lock']) {
      final p = tester.renderObject<RenderParagraph>(find.text(title));
      expect(p.didExceedMaxLines, isFalse, reason: title);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('the page fades out behind the clock once scrolled',
      (tester) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 48);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: _providers(),
      child: MaterialApp(theme: AppTheme.dark, home: const ProfileScreen()),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    // The sky is untouched at rest.
    expect(fadeAlpha(tester), 0);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pump();
    expect(fadeAlpha(tester), 1);
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pump(const Duration(seconds: 1));
    expect(fadeAlpha(tester), 0);
  });
}
