import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/screens/categories_screen.dart';
import 'package:expense_tracker/services/category_service.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/app_fab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a new category cannot take the name of a built-in one',
      (tester) async {
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
    await tester.binding.setSurfaceSize(const Size(390, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final cats = CategoryProvider();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => TransactionProvider()),
        ChangeNotifierProvider.value(value: cats),
      ],
      child: MaterialApp(theme: AppTheme.dark, home: const CategoriesScreen()),
    ));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byType(AppFab));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'food');
    await tester.pump();

    expect(find.text('You already have a category with this name'),
        findsOneWidget);
    await tester.tap(find.text('Add category').last);
    await tester.pumpAndSettle();
    expect(cats.customExpenseCategories, isEmpty);
  });

  group('an old duplicate name', () {
    late TransactionProvider tx;
    late CategoryProvider cats;

    setUp(() async {
      LocalDb.useDatabase(await databaseFactoryMemory
          .openDatabase(sembastInMemoryDatabasePath));
      // Data saved before names had to be unique: a custom "Food" next to
      // the built-in one, and a Food expense.
      await TransactionService().addTransaction(
          userId: '',
          title: 'Lunch',
          amount: 900,
          type: 'expense',
          category: 'Food',
          date: DateTime(2026, 12, 1));
      await CategoryService().addCustomCategory(
          userId: '',
          name: 'Food',
          icon: 'restaurant',
          color: 0xFFF472B6,
          type: 'expense');
      tx = TransactionProvider();
      cats = CategoryProvider();
      await tx.fetchTransactions('');
      await cats.fetchCustomCategories('');
    });

    testWidgets('deleting it keeps the built-in rows', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ProfileProvider()),
          ChangeNotifierProvider.value(value: tx),
          ChangeNotifierProvider.value(value: cats),
        ],
        child:
            MaterialApp(theme: AppTheme.dark, home: const CategoriesScreen()),
      ));
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.bySemanticsLabel('Delete Food'));
      await tester.pumpAndSettle();
      expect(find.textContaining('stay with the other "Food"'), findsOneWidget);
      await tester.tap(find.text('Delete').last);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();

      expect(cats.customExpenseCategories, isEmpty);
      expect(
          tx.allTransactions.where((t) => t.category == 'Food'), hasLength(1));
    });
  });
}
