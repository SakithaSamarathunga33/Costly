import 'package:expense_tracker/models/budget_model.dart';
import 'package:expense_tracker/models/debt_model.dart';
import 'package:expense_tracker/models/recurring_transaction_model.dart';
import 'package:expense_tracker/services/budget_service.dart';
import 'package:expense_tracker/services/category_service.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/debt_service.dart';
import 'package:expense_tracker/services/recurring_transaction_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

const _user = kLocalUserId;

void main() {
  late CategoryService categories;
  final budgets = BudgetService();
  final recurring = RecurringTransactionService();
  final debts = DebtService();

  setUp(() async {
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
    categories = CategoryService();
  });

  Future<String> pets() async => (await categories.addCustomCategory(
      userId: _user,
      name: 'Pets',
      icon: 'pets',
      color: 0xFF000000,
      type: 'expense'))['id'] as String;

  Future<RecurringTransactionModel> template(String type) =>
      recurring.add(RecurringTransactionModel(
        id: '',
        userId: _user,
        title: 'Vet',
        amount: 10,
        type: type,
        category: 'Pets',
        frequency: 'monthly',
        nextDueDate: DateTime(2026, 12, 1),
      ));

  Future<void> seed() async {
    await budgets.saveBudget(BudgetModel(
        id: BudgetModel.docId(_user, 2026, 12),
        userId: _user,
        year: 2026,
        month: 12,
        overall: 500,
        categories: {'Pets': 80, 'Food': 100}));
    await debts.add(DebtModel(
      id: '',
      userId: _user,
      name: 'Collar',
      person: 'Koko',
      totalAmount: 90,
      debtType: 'owed_by_me',
      createdAt: DateTime(2026, 12, 1),
      installments: 3,
      purchaseDate: DateTime(2026, 12, 1),
      category: 'Pets',
    ));
  }

  test('renaming moves budget limits, templates and plans with it', () async {
    final id = await pets();
    await seed();
    await template('expense');
    await template('income'); // another type: must stay put

    await categories.updateCustomCategory(
        userId: _user,
        categoryId: id,
        name: 'Animals',
        icon: 'pets',
        color: 0xFF000000,
        type: 'expense');

    final budget = (await budgets.getBudget(_user, 2026, 12))!;
    expect(budget.categories, {'Animals': 80, 'Food': 100});
    final all = await recurring.getAll(_user);
    expect(all.singleWhere((r) => r.type == 'expense').category, 'Animals');
    expect(all.singleWhere((r) => r.type == 'income').category, 'Pets');
    expect((await debts.getAll(_user)).single.category, 'Animals');
  });

  test(
      'renaming an old duplicate leaves the shared records with the other '
      'category', () async {
    final id = await pets();
    await seed();
    await template('expense');

    await categories.updateCustomCategory(
        userId: _user,
        categoryId: id,
        name: 'Animals',
        icon: 'pets',
        color: 0xFF000000,
        type: 'expense',
        keepRelated: true);

    final budget = (await budgets.getBudget(_user, 2026, 12))!;
    expect(budget.categories, {'Pets': 80, 'Food': 100});
    expect((await recurring.getAll(_user)).single.category, 'Pets');
    expect((await debts.getAll(_user)).single.category, 'Pets');
  });

  test('a style-only edit leaves related records alone', () async {
    final id = await pets();
    await seed();

    await categories.updateCustomCategory(
        userId: _user,
        categoryId: id,
        name: 'Pets',
        icon: 'pets',
        color: 0xFF111111,
        type: 'expense');

    expect((await budgets.getBudget(_user, 2026, 12))!.categories['Pets'], 80);
  });

  test('deleting drops the limit and moves templates and plans to Other',
      () async {
    final id = await pets();
    await seed();
    await template('expense');

    await categories.deleteCustomCategory(_user, id);

    final budget = (await budgets.getBudget(_user, 2026, 12))!;
    expect(budget.categories, {'Food': 100});
    expect((await recurring.getAll(_user)).single.category, 'Other');
    expect((await debts.getAll(_user)).single.category, 'Other');
    expect(await categories.getCustomCategories(_user), isEmpty);
  });

  test('deleting a restyled built-in record touches nothing else', () async {
    final style = await categories.addCustomCategory(
        userId: _user,
        name: 'Food',
        icon: 'restaurant',
        color: 0xFF000000,
        type: 'expense',
        builtIn: true);
    await seed();

    await categories.deleteCustomCategory(_user, style['id'] as String);

    expect((await budgets.getBudget(_user, 2026, 12))!.categories['Food'], 100);
  });
}
