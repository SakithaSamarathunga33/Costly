import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/services/category_service.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

const _user = kLocalUserId;

class _Failing extends CategoryService {
  @override
  Future<List<Map<String, dynamic>>> getCustomCategories(String userId) async =>
      throw Exception('disk');
}

void main() {
  late CategoryProvider cats;

  setUp(() async {
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
    cats = CategoryProvider();
  });

  Future<bool> add(String name, {String type = 'expense'}) =>
      cats.addCustomCategory(
          userId: _user,
          name: name,
          icon: 'pets',
          color: 0xFF000000,
          type: type);

  group('names are unique per type', () {
    test('a built-in name is refused, ignoring case and spaces', () async {
      expect(await add('Food'), isFalse);
      expect(await add('  fOOd '), isFalse);
      expect(cats.customExpenseCategories, isEmpty);
      expect(cats.error, contains('already'));
    });

    test('an existing custom name is refused', () async {
      expect(await add('Pets'), isTrue);
      expect(await add('pets'), isFalse);
      expect(cats.customExpenseCategories, hasLength(1));
    });

    test('the same name is fine for the other type', () async {
      expect(await add('Food', type: 'income'), isTrue);
    });

    test('nameTaken answers for both types', () async {
      await add('Pets');
      expect(cats.nameTaken('PETS', 'expense'), isTrue);
      expect(cats.nameTaken('Pets', 'income'), isFalse);
      expect(cats.nameTaken('Salary', 'income'), isTrue);
      expect(cats.nameTaken('', 'income'), isFalse);
    });

    test('renaming onto another category is refused', () async {
      await add('Pets');
      await add('Garden');
      final garden = cats.customExpenseCategories
          .firstWhere((c) => c['name'] == 'Garden')['id'] as String;

      final ok = await cats.updateCustomCategory(
          userId: _user,
          categoryId: garden,
          name: 'food',
          icon: 'pets',
          color: 1,
          type: 'expense');

      expect(ok, isFalse);
      expect(cats.customExpenseCategories.map((c) => c['name']),
          contains('Garden'));
    });

    test('keeping or re-casing its own name is allowed', () async {
      await add('Pets');
      final id = cats.customExpenseCategories.single['id'] as String;
      Future<bool> rename(String n) => cats.updateCustomCategory(
          userId: _user,
          categoryId: id,
          name: n,
          icon: 'pets',
          color: 1,
          type: 'expense');

      expect(await rename('Pets'), isTrue);
      expect(await rename('PETS'), isTrue);
      expect(cats.customExpenseCategories.single['name'], 'PETS');
    });

    test('restyling a built-in is still allowed, twice', () async {
      Future<bool> style(int color) => cats.saveBuiltInStyle(
          userId: _user,
          name: 'Food',
          icon: 'pets',
          color: color,
          type: 'expense');

      expect(await style(1), isTrue);
      expect(await style(2), isTrue);
    });
  });

  test('a failed fetch is kept in error for a screen to show', () async {
    final failing = CategoryProvider(service: _Failing());

    await failing.fetchCustomCategories(_user);

    expect(failing.error, isNotNull);
    expect(failing.isLoading, isFalse);
  });
}
