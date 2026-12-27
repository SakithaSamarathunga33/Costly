import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/savings_goal_provider.dart';
import 'package:expense_tracker/screens/savings_goals_screen.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/layout/aurora_page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  late SavingsGoalProvider goals;

  Future<void> seed({bool withGoals = true}) async {
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
    goals = SavingsGoalProvider();
    if (!withGoals) return;
    for (final (name, target, saved) in [
      ('Emergency fund', 300000.0, 186000.0),
      ('New laptop', 150000.0, 76000.0),
    ]) {
      await goals.addGoal(
          userId: kLocalUserId,
          name: name,
          targetAmount: target,
          icon: 'savings',
          color: 0xFFC084FC);
      await goals.contribute(goals.goals.last.id, saved);
    }
  }

  Future<void> pumpScreen(WidgetTester tester,
      {bool withGoals = true, double textScale = 1, ThemeData? theme}) async {
    await tester.runAsync(() => seed(withGoals: withGoals));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider.value(value: goals),
      ],
      child: MaterialApp(
          theme: theme ?? AppTheme.dark,
          home: const SavingsGoalsScreen(),
          builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: textScale,
              maxScaleFactor: textScale,
              child: child!)),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the header shows everything saved and the featured goal leads',
      (tester) async {
    await pumpScreen(tester);

    expect(find.byType(AuroraPageHeader), findsOneWidget);
    expect(find.textContaining('262,000'), findsOneWidget);
    expect(find.text('saved so far'), findsOneWidget);
    expect(find.textContaining(RegExp(r'of .*300,000')), findsOneWidget);
    expect(find.textContaining('% there'), findsOneWidget);
    expect(find.text('Add money'), findsOneWidget);
    expect(find.text('Other goals'), findsOneWidget);
    expect(find.text('New laptop'), findsOneWidget);
  });

  testWidgets('tapping another goal features it', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('New laptop'));
    await tester.pump(const Duration(milliseconds: 300));

    // It leads now: its name is the first on the page.
    expect(tester.getTopLeft(find.text('New laptop')).dy,
        lessThan(tester.getTopLeft(find.text('Other goals')).dy));
  });

  testWidgets('each goal row has its own named More menu', (tester) async {
    await pumpScreen(tester);

    expect(find.byTooltip('More options for New laptop'), findsOneWidget);
    expect(find.byTooltip('More'), findsNothing);
  });

  testWidgets('Add money opens the contribute sheet', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('Add money'));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('Add to Emergency fund'), findsOneWidget);
  });

  testWidgets('with no goals the header keeps its line and add button',
      (tester) async {
    await pumpScreen(tester, withGoals: false);

    expect(find.text('Plan and achieve your goals'), findsOneWidget);
    expect(find.text('No savings goals yet'), findsOneWidget);
    expect(find.bySemanticsLabel('Add savings goal'), findsOneWidget);
  });

  for (final theme in [('dark', AppTheme.dark), ('light', AppTheme.light)]) {
    testWidgets('lays out with real rows at 2x text (${theme.$1})',
        (tester) async {
      await pumpScreen(tester, textScale: 2, theme: theme.$2);
      expect(tester.takeException(), isNull);
    });
  }
}
