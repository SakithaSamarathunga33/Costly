import 'dart:io';

import 'package:expense_tracker/models/budget_model.dart';
import 'package:expense_tracker/models/debt_model.dart';
import 'package:expense_tracker/models/recurring_transaction_model.dart';
import 'package:expense_tracker/models/savings_goal_model.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/services/budget_service.dart';
import 'package:expense_tracker/services/category_service.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/debt_service.dart';
import 'package:expense_tracker/services/local_photos.dart';
import 'package:expense_tracker/services/recurring_transaction_service.dart';
import 'package:expense_tracker/services/savings_goal_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/services/wallet_service.dart';
import 'package:expense_tracker/utils/split.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sembast/sembast_memory.dart';

const _user = kLocalUserId;

Future<TransactionModel> _addExpense(
  TransactionService service, {
  String title = 'Lunch',
  String category = 'Food',
  DateTime? date,
  String? receiptUrl,
}) =>
    service.addTransaction(
      userId: _user,
      title: title,
      amount: 10,
      type: 'expense',
      category: category,
      date: date ?? DateTime(2026, 9, 1),
      receiptUrl: receiptUrl,
    );

void main() {
  setUp(() async {
    LocalDb.useDatabase(
        await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath));
  });

  group('newLocalId', () {
    test('does not repeat across many ids', () {
      final ids = List.generate(2000, (_) => newLocalId());
      expect(ids.toSet().length, ids.length);
    });
  });

  group('TransactionService', () {
    final service = TransactionService();

    test('reads back what was added, newest first', () async {
      await _addExpense(service, title: 'Old', date: DateTime(2026, 1, 1));
      await _addExpense(service, title: 'New', date: DateTime(2026, 9, 1));

      final rows = await service.getTransactions(_user);

      expect(rows.map((t) => t.title), ['New', 'Old']);
      expect(rows.first.date, DateTime(2026, 9, 1));
    });

    test('rejects an empty title and a zero amount', () async {
      await expectLater(
        service.addTransaction(
            userId: _user,
            title: ' ',
            amount: 1,
            type: 'expense',
            category: 'Food',
            date: DateTime(2026)),
        throwsException,
      );
      await expectLater(
        service.addTransaction(
            userId: _user,
            title: 'x',
            amount: 0,
            type: 'expense',
            category: 'Food',
            date: DateTime(2026)),
        throwsException,
      );
      expect(await service.getTransactions(_user), isEmpty);
    });

    test('an edit that removes the receipt leaves no old link behind',
        () async {
      final row = await _addExpense(service, receiptUrl: 'receipts/a.jpg');

      await service.updateTransaction(row.copyWith(receiptUrl: null));

      expect((await service.getTransactions(_user)).single.receiptUrl, isNull);
    });

    test('an edit keeps the split a row belongs to', () async {
      final rows = await service.addSplitTransactions(
        userId: _user,
        title: 'Bill',
        parts: const [
          SplitPart('Food', 6),
          SplitPart('Bills', 4),
        ],
        date: DateTime(2026, 9, 1),
      );

      await service.updateTransaction(rows.first.copyWith(title: 'Dinner'));

      final saved = await service.getTransactions(_user);
      expect(saved.map((t) => t.splitId).toSet(), {rows.first.splitId});
      expect(saved.map((t) => t.title).toSet(), {'Dinner', 'Bill'});
    });

    test('deletes one row and many rows', () async {
      final a = await _addExpense(service);
      final b = await _addExpense(service);
      final c = await _addExpense(service);

      await service.deleteTransaction(a.id);
      await service.deleteTransactions([b.id]);

      expect((await service.getTransactions(_user)).single.id, c.id);
    });

    test('updateMany patches only the fields given', () async {
      final row = await _addExpense(service);

      await service.updateMany({
        row.id: {'walletId': 'w2'},
      });

      final saved = (await service.getTransactions(_user)).single;
      expect(saved.walletId, 'w2');
      expect(saved.title, row.title);
    });

    test('deletes by category, scoped to a type when one is given', () async {
      await _addExpense(service, category: 'Food');
      await _addExpense(service, category: 'Bills');
      await service.addTransaction(
          userId: _user,
          title: 'Refund',
          amount: 5,
          type: 'income',
          category: 'Food',
          date: DateTime(2026));

      await service.deleteTransactionsByCategory(_user, 'Food', 'expense');

      expect((await service.getTransactions(_user)).map((t) => t.category),
          unorderedEquals(['Bills', 'Food']));
    });

    test('renames a category only for the matching type', () async {
      await _addExpense(service, category: 'Food');
      await service.addTransaction(
          userId: _user,
          title: 'Refund',
          amount: 5,
          type: 'income',
          category: 'Food',
          date: DateTime(2026));

      await service.renameCategoryInTransactions(
          userId: _user,
          oldCategory: 'Food',
          newCategory: 'Meals',
          type: 'expense');

      expect((await service.getTransactions(_user)).map((t) => t.category),
          unorderedEquals(['Meals', 'Food']));
    });

    test('restores deleted rows under new ids', () async {
      final row = await _addExpense(service);
      await service.deleteTransaction(row.id);

      final restored = await service.restoreMany([row]);

      expect(restored.single.id, isNot(row.id));
      expect((await service.getTransactions(_user)).single.title, row.title);
    });
  });

  group('photos', () {
    late Directory root;

    setUp(() async {
      root = await Directory.systemTemp.createTemp('costly_photos_test');
      LocalPhotos.useRoot(root);
    });

    tearDown(() => root.delete(recursive: true));

    Future<XFile> picked(String fileName) async {
      final file = File('${root.path}/$fileName');
      await file.writeAsBytes([1, 2, 3]);
      return XFile(file.path);
    }

    test('saves a copy under a generated, valid name', () async {
      final name = await LocalPhotos.save(await picked('Pic.PNG'),
          folder: kReceiptsFolder);

      expect(name, matches(kPhotoNamePattern));
      expect(name, endsWith('.png'));
      expect(await LocalPhotos.fileOf(name).readAsBytes(), [1, 2, 3]);
    });

    test('an unknown extension is stored as a jpg, never as given', () async {
      final name = await LocalPhotos.save(await picked('evil.sh'),
          folder: kReceiptsFolder);

      expect(name, matches(kPhotoNamePattern));
      expect(name, endsWith('.jpg'));
    });

    test('deleting a missing photo is not an error', () async {
      await LocalPhotos.delete('receipts/nothing.jpg');
      await LocalPhotos.delete(null);
    });

    test('the start-up sweep keeps receipts still in use', () async {
      final service = TransactionService();
      final used = await LocalPhotos.save(await picked('a.jpg'),
          folder: kReceiptsFolder);
      final orphan = await LocalPhotos.save(await picked('b.jpg'),
          folder: kReceiptsFolder);
      await _addExpense(service, receiptUrl: used);

      await service.sweepOrphanReceipts();

      expect(await LocalPhotos.fileOf(used).exists(), isTrue);
      expect(await LocalPhotos.fileOf(orphan).exists(), isFalse);
    });

    test('fileOf refuses a name that could leave the photo folders', () {
      for (final bad in [
        '../costly.db',
        'receipts/../../costly.db',
        'receipts/a/b.jpg',
        'other/a.jpg',
        'receipts/a.exe',
        '/etc/passwd',
        '',
      ]) {
        expect(() => LocalPhotos.fileOf(bad), throwsArgumentError, reason: bad);
      }
    });

    test('delete ignores a name outside the pattern instead of touching it',
        () async {
      final outside = File('${root.path}/costly.db')..writeAsBytesSync([1]);

      await LocalPhotos.delete('../costly.db');

      expect(await outside.exists(), isTrue);
    });

    test('the sweep and the name list leave odd files in the folder alone',
        () async {
      final odd = File('${root.path}/receipts/notes.txt');
      await odd.parent.create(recursive: true);
      await odd.writeAsBytes([1]);

      await LocalPhotos.deleteUnreferenced(kReceiptsFolder, {});

      expect(await odd.exists(), isTrue);
      expect(await LocalPhotos.allNames(), isEmpty);
    });

    test('the sweep refuses a folder that is not a photo folder', () {
      expect(
          () => LocalPhotos.deleteUnreferenced('..', {}), throwsArgumentError);
    });

    test('the sweep leaves profile photos alone', () async {
      final avatar =
          await LocalPhotos.save(await picked('c.jpg'), folder: kAvatarsFolder);

      await TransactionService().sweepOrphanReceipts();

      expect(await LocalPhotos.fileOf(avatar).exists(), isTrue);
    });
  });

  group('DebtService', () {
    final service = DebtService();
    DebtModel debt() => DebtModel(
          id: '',
          userId: _user,
          name: 'Loan',
          person: 'Sam',
          totalAmount: 100,
          debtType: 'owed_by_me',
          createdAt: DateTime(2026, 1, 1),
          dueDate: DateTime(2026, 6, 1),
        );

    test('adds, updates the paid amount and deletes', () async {
      final added = await service.add(debt());
      expect(added.id, isNotEmpty);

      await service.update(added.copyWith(paidAmount: 40));
      final saved = (await service.getAll(_user)).single;
      expect(saved.paidAmount, 40);
      expect(saved.dueDate, DateTime(2026, 6, 1));

      await service.delete(added.id);
      expect(await service.getAll(_user), isEmpty);
    });
  });

  group('WalletService', () {
    final service = WalletService();
    WalletModel wallet(String id) => WalletModel(
          id: id,
          userId: _user,
          name: 'Main',
          icon: 'wallet',
          color: 1,
          createdAt: DateTime(2026, 1, 1),
        );

    test('a wallet with an id cannot be created twice', () async {
      await service.add(wallet('fixed'));
      await service.add(wallet('fixed'));

      expect((await service.getAll(_user)).single.id, 'fixed');
    });

    test('generates an id when none is given', () async {
      final added = await service.add(wallet(''));
      expect(added.id, isNotEmpty);
    });

    test('updates and deletes', () async {
      final added = await service.add(wallet(''));

      await service.update(added.copyWith(name: 'Bank', openingBalance: 50));
      final saved = (await service.getAll(_user)).single;
      expect(saved.name, 'Bank');
      expect(saved.openingBalance, 50);

      await service.delete(added.id);
      expect(await service.getAll(_user), isEmpty);
    });
  });

  group('SavingsGoalService', () {
    final service = SavingsGoalService();

    test('update can clear the deadline', () async {
      final added = await service.add(SavingsGoalModel(
        id: '',
        userId: _user,
        name: 'Trip',
        targetAmount: 100,
        icon: 'flight',
        color: 1,
        deadline: DateTime(2027, 1, 1),
        createdAt: DateTime(2026, 1, 1),
      ));
      expect((await service.getAll(_user)).single.deadline, DateTime(2027));

      await service.update(SavingsGoalModel(
        id: added.id,
        userId: _user,
        name: 'Trip',
        targetAmount: 100,
        savedAmount: 25,
        icon: 'flight',
        color: 1,
        createdAt: added.createdAt,
      ));

      final saved = (await service.getAll(_user)).single;
      expect(saved.deadline, isNull);
      expect(saved.savedAmount, 25);
    });
  });

  group('BudgetService', () {
    final service = BudgetService();

    test('returns null for a month with no budget', () async {
      expect(await service.getBudget(_user, 2026, 9), isNull);
    });

    test('saving twice keeps one budget per month', () async {
      BudgetModel budget(double limit) => BudgetModel(
            id: BudgetModel.docId(_user, 2026, 9),
            userId: _user,
            year: 2026,
            month: 9,
            overall: limit,
          );

      await service.saveBudget(budget(100));
      await service.saveBudget(budget(200));

      expect((await service.getBudget(_user, 2026, 9))?.overall, 200);
    });
  });

  group('CategoryService', () {
    final service = CategoryService();

    test('adds, updates and deletes a custom category', () async {
      final added = await service.addCustomCategory(
          userId: _user, name: 'Pets', icon: 'pets', color: 1, type: 'expense');

      await service.updateCustomCategory(
          userId: _user,
          categoryId: added['id'] as String,
          name: 'Animals',
          icon: 'pets',
          color: 2,
          type: 'expense');

      final saved = (await service.getCustomCategories(_user)).single;
      expect(saved['id'], added['id']);
      expect(saved['name'], 'Animals');

      await service.deleteCustomCategory(_user, added['id'] as String);
      expect(await service.getCustomCategories(_user), isEmpty);
    });
  });

  group('RecurringTransactionService', () {
    final service = RecurringTransactionService();
    final transactions = TransactionService();
    RecurringTransactionModel template({DateTime? next}) =>
        RecurringTransactionModel(
          id: '',
          userId: _user,
          title: 'Rent',
          amount: 50,
          type: 'expense',
          category: 'Bills',
          frequency: 'monthly',
          nextDueDate: next ?? DateTime(2026, 9, 1),
        );
    TransactionModel row(String id) => TransactionModel(
          id: id,
          userId: _user,
          title: 'Rent',
          amount: 50,
          type: 'expense',
          category: 'Bills',
          date: DateTime(2026, 9, 1),
        );

    test('books rows and advances the template; a re-run does not duplicate',
        () async {
      final added = await service.add(template());
      final advanced = RecurringTransactionModel(
        id: added.id,
        userId: _user,
        title: 'Rent',
        amount: 50,
        type: 'expense',
        category: 'Bills',
        frequency: 'monthly',
        nextDueDate: DateTime(2026, 10, 1),
      );

      await service.bookAndAdvance(advanced, [row('${added.id}_20260901')]);
      await service.bookAndAdvance(advanced, [row('${added.id}_20260901')]);

      expect(await transactions.getTransactions(_user), hasLength(1));
      expect((await service.getAll(_user)).single.nextDueDate,
          DateTime(2026, 10, 1));
    });

    test('deletes a template', () async {
      final added = await service.add(template());
      await service.delete(added.id);
      expect(await service.getAll(_user), isEmpty);
    });
  });

  group('committed', () {
    test('reports a failed write and rethrows it', () async {
      WriteFailures.notifier.value = null;

      await expectLater(
        committed<void>((_) async => throw StateError('disk full')),
        throwsStateError,
      );

      expect(WriteFailures.notifier.value, isNotNull);
    });
  });
}
