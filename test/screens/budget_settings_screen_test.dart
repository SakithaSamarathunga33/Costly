import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/screens/budget_settings.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/app_button.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/layout/aurora_page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds a budget, but every later read fails.
class _Unreadable extends BudgetProvider {
  bool _read = false;

  @override
  String? get error => _read ? "Couldn't load your budget" : null;

  @override
  Future<void> fetchBudget(String userId, DateTime month) async {
    _read = true;
    notifyListeners();
  }
}

void main() {
  final symbol = ProfileProvider().currencySymbol;
  late TransactionProvider tx;
  late BudgetProvider budgets;

  /// This month: a 10,000 limit, Food over its 1,000, Transport near its.
  Future<void> seed({double overall = 10000, bool unreadable = false}) async {
    LocalDb.useDatabase(
      await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath),
    );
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
    budgets = unreadable ? _Unreadable() : BudgetProvider();
    await budgets.saveBudget(
      userId: kLocalUserId,
      month: month,
      overall: overall,
      categories: const {'Food': 1000, 'Transport': 1000},
    );
    await budgets.fetchBudget(kLocalUserId, month);
  }

  Future<void> pumpScreen(WidgetTester tester,
      {double textScale = 1,
      ThemeData? theme,
      Size size = const Size(390, 844),
      double overall = 10000,
      bool unreadable = false}) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => seed(overall: overall, unreadable: unreadable));
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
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
            child: child!,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the aurora header shows what is left of the month', (
    tester,
  ) async {
    await pumpScreen(tester);

    expect(find.byType(AuroraPageHeader), findsOneWidget);
    expect(find.text('Budget'), findsOneWidget);
    expect(find.text('Left to spend'), findsOneWidget);
    expect(find.textContaining('7,950'), findsOneWidget);
    expect(find.textContaining('2,050 spent of'), findsOneWidget);
  });

  testWidgets('category rows say near and over in an icon and a word', (
    tester,
  ) async {
    await pumpScreen(tester);

    expect(find.text('By category'), findsOneWidget);
    expect(find.textContaining('Over by'), findsOneWidget);
    expect(find.byIcon(Symbols.error_rounded), findsOneWidget);
    expect(find.text('Near limit'), findsOneWidget);
    expect(find.byIcon(Symbols.warning_rounded), findsOneWidget);
  });

  /// Opens a limit's amount pad, clears it and types [keys].
  Future<void> typeLimit(WidgetTester tester, String label, String keys) async {
    await tester.tap(find.bySemanticsLabel(RegExp('^$label, ')));
    await tester.pumpAndSettle();
    await tester.longPress(find.byIcon(Symbols.backspace_rounded));
    await tester.pump();
    for (final k in keys.split('')) {
      await tester.tap(
        find.descendant(of: find.byType(AmountKeypad), matching: find.text(k)),
      );
      await tester.pump();
    }
  }

  testWidgets('limits read like every other amount', (tester) async {
    await pumpScreen(tester);

    expect(find.text('$symbol 10,000'), findsOneWidget);
    expect(find.text('$symbol 1,000'), findsNWidgets(2));
    expect(find.text('10000'), findsNothing);
    expect(find.text('No limit'), findsWidgets);
  });

  testWidgets('counts today among the days left, as Home does', (tester) async {
    await pumpScreen(tester);

    final now = DateTime.now();
    final days = DateTime(now.year, now.month + 1, 0).day - now.day + 1;
    expect(
      find.textContaining(
        days == 1 ? '1 day to go' : 'a day for $days\u00A0days',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('1 days'), findsNothing);
  });

  testWidgets('spending exactly the limit is not over it, as on Home',
      (tester) async {
    await pumpScreen(tester, overall: 2050);

    expect(find.text('Left to spend'), findsOneWidget);
    expect(find.text('Over budget by'), findsNothing);
    expect(find.text('Over budget'), findsNothing);
    expect(find.text('Limit reached'), findsOneWidget);
  });

  testWidgets('another month has no days left', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.bySemanticsLabel('Previous month'));
    await tester.pump();

    expect(find.textContaining('a day for'), findsNothing);
    expect(find.textContaining('to go'), findsNothing);
  });

  testWidgets("a month that cannot be read never offers another's limits",
      (tester) async {
    await pumpScreen(tester, unreadable: true);

    expect(find.text("Couldn't load your budget"), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Monthly limit, ')), findsNothing);
    expect(
        tester
            .widget<AppButton>(find.widgetWithText(AppButton, 'Save budget'))
            .onPressed,
        isNull);
  });

  testWidgets('a smaller limit from the pad turns the header to over budget', (
    tester,
  ) async {
    await pumpScreen(tester);

    await typeLimit(tester, 'Monthly limit', '1000');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.byType(AmountKeypad), findsNothing);
    expect(find.text('Over budget by'), findsOneWidget);
    expect(find.textContaining('1,050'), findsWidgets);
    expect(find.text('Over budget'), findsOneWidget);
  });

  testWidgets('closing the pad keeps the old limit', (tester) async {
    await pumpScreen(tester);

    await typeLimit(tester, 'Monthly limit', '5');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('$symbol 10,000'), findsOneWidget);
  });

  testWidgets('an empty pad takes the limit off and Save keeps cents', (
    tester,
  ) async {
    await pumpScreen(tester);

    await typeLimit(tester, 'Limit for Food', '');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    await typeLimit(tester, 'Limit for Transport', '1234.5');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('$symbol 1,234.50'), findsOneWidget);

    // In real time: the write waits on the database's own timers.
    await tester.runAsync(() async {
      await tester.tap(find.text('Save budget'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(budgets.budget?.categories, {'Transport': 1234.5});
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a refused key says why under the figure', (tester) async {
    await pumpScreen(tester);

    await typeLimit(tester, 'Monthly limit', '1234567891');
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Up to 9 digits'), findsOneWidget);
  });

  testWidgets('the pad fits a small phone at 2x text', (tester) async {
    await pumpScreen(tester, textScale: 2, size: const Size(360, 640));
    await tester.ensureVisible(
      find.bySemanticsLabel(RegExp('^Monthly limit, ')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('^Monthly limit, ')));
    await tester.pumpAndSettle();
    expect(find.byType(AmountKeypad), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final theme in [('dark', AppTheme.dark), ('light', AppTheme.light)]) {
    testWidgets('lays out with real rows at 2x text (${theme.$1})', (
      tester,
    ) async {
      await pumpScreen(tester, textScale: 2, theme: theme.$2);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('rows fit a narrow phone just below the large layout',
      (tester) async {
    await pumpScreen(tester, textScale: 1.3, size: const Size(360, 640));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the limit pills grow with the text size', (tester) async {
    final monthly = find.bySemanticsLabel(RegExp('^Monthly limit, '));
    await pumpScreen(tester);
    final normal = tester.getSize(monthly);
    expect(normal.height, greaterThanOrEqualTo(48));
    await pumpScreen(tester, textScale: 2);
    expect(tester.getSize(monthly).width, greaterThan(normal.width));
    expect(tester.takeException(), isNull);
  });
}
