import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/screens/budget_settings.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/layout/aurora_page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late TransactionProvider tx;
  late BudgetProvider budgets;

  /// This month: a 10,000 limit, Food over its 1,000, Transport near its.
  Future<void> seed() async {
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
    final now = DateTime.now();
    final month = DateTime(now.year, now.month, 1);
    for (final (category, amount) in [('Food', 1200.0), ('Transport', 850.0)]) {
      await TransactionService().addTransaction(
        userId: kLocalUserId,
        title: category,
        amount: amount,
        type: 'expense',
        category: category,
        date: month,
      );
    }
    tx = TransactionProvider();
    await tx.fetchTransactions(kLocalUserId);
    budgets = BudgetProvider();
    await budgets.saveBudget(
      userId: kLocalUserId,
      month: month,
      overall: 10000,
      categories: const {'Food': 1000, 'Transport': 1000},
    );
    await budgets.fetchBudget(kLocalUserId, month);
  }

  Future<void> pumpScreen(WidgetTester tester,
      {double textScale = 1, ThemeData? theme}) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(seed);
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider.value(value: tx),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider.value(value: budgets),
      ],
      child: MaterialApp(
          theme: theme ?? AppTheme.dark,
          home: const BudgetSettingsScreen(),
          builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: textScale,
              maxScaleFactor: textScale,
              child: child!)),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the aurora header shows what is left of the month',
      (tester) async {
    await pumpScreen(tester);

    expect(find.byType(AuroraPageHeader), findsOneWidget);
    expect(find.text('Budget'), findsOneWidget);
    expect(find.text('Left to spend'), findsOneWidget);
    expect(find.textContaining('7,950'), findsOneWidget);
    expect(find.textContaining('2,050 spent of'), findsOneWidget);
  });

  testWidgets('category rows say near and over in an icon and a word',
      (tester) async {
    await pumpScreen(tester);

    expect(find.text('By category'), findsOneWidget);
    expect(find.textContaining('Over by'), findsOneWidget);
    expect(find.byIcon(Symbols.error_rounded), findsOneWidget);
    expect(find.text('Near limit'), findsOneWidget);
    expect(find.byIcon(Symbols.warning_rounded), findsOneWidget);
  });

  testWidgets('typing a smaller limit turns the header figure to over budget',
      (tester) async {
    await pumpScreen(tester);

    await tester.enterText(find.byType(TextField).first, '1000');
    await tester.pump();

    expect(find.text('Over budget by'), findsOneWidget);
    expect(find.textContaining('1,050'), findsWidgets);
    expect(find.text('Over budget'), findsOneWidget);
  });

  for (final theme in [('dark', AppTheme.dark), ('light', AppTheme.light)]) {
    testWidgets('lays out with real rows at 2x text (${theme.$1})',
        (tester) async {
      await pumpScreen(tester, textScale: 2, theme: theme.$2);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the limit fields grow with the text size', (tester) async {
    await pumpScreen(tester);
    final normal = tester.getSize(find.byType(TextField).first).width;
    final normalRow = tester.getSize(find.byType(TextField).last).width;
    await pumpScreen(tester, textScale: 2);
    expect(tester.getSize(find.byType(TextField).first).width,
        greaterThan(normal));
    expect(tester.getSize(find.byType(TextField).last).width,
        greaterThan(normalRow));
    expect(tester.takeException(), isNull);
  });
}
