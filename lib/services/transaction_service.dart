import 'package:flutter/foundation.dart';

import 'database_service.dart';
import 'local_photos.dart';
import '../models/transaction_model.dart';
import '../utils/split.dart';

/// Service handling transaction CRUD operations on the device.
class TransactionService {
  final LocalStore _transactions = localStore('transactions');

  /// Add a new transaction (expense or income)
  Future<TransactionModel> addTransaction({
    required String userId,
    required String title,
    required double amount,
    required String type,
    required String category,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
    String? splitId,
    String? walletId,
    String? toWalletId,
  }) async {
    if (title.trim().isEmpty) throw Exception('Title is required');
    if (amount <= 0) throw Exception('Amount must be greater than zero');

    final transaction = TransactionModel(
      id: newLocalId(),
      userId: userId,
      title: title.trim(),
      amount: amount,
      type: type,
      category: category,
      date: date,
      notes: notes.trim(),
      tags: tags,
      receiptUrl: receiptUrl,
      splitId: splitId,
      walletId: walletId,
      toWalletId: toWalletId,
    );

    await committed((db) =>
        _transactions.record(transaction.id).put(db, transaction.toMap()));
    return transaction;
  }

  /// Saves one bill split across categories as linked expense rows in a
  /// single transaction. Every row shares a new `splitId` plus the bill's
  /// title, date, notes, tags and receipt.
  Future<List<TransactionModel>> addSplitTransactions({
    required String userId,
    required String title,
    required List<SplitPart> parts,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
    String? walletId,
  }) async {
    if (title.trim().isEmpty) throw Exception('Title is required');
    final splitId = newLocalId();
    final rows = [
      for (final part in parts)
        TransactionModel(
          id: newLocalId(),
          userId: userId,
          title: title.trim(),
          amount: part.amount,
          type: 'expense',
          category: part.category,
          date: date,
          notes: notes.trim(),
          tags: tags,
          receiptUrl: receiptUrl,
          splitId: splitId,
          walletId: walletId,
        ),
    ];
    await _putAll(rows);
    return rows;
  }

  Future<void> _putAll(List<TransactionModel> rows) =>
      committed((db) => db.transaction((txn) async {
            for (final row in rows) {
              await _transactions.record(row.id).put(txn, row.toMap());
            }
          }));

  /// Get all transactions for a user, sorted by newest first
  Future<List<TransactionModel>> getTransactions(String userId) async {
    final records =
        await _transactions.find(await LocalDb.db, finder: forUser(userId));
    final list =
        records.map((r) => TransactionModel.fromMap(r.value, r.key)).toList();
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  /// Delete a transaction
  Future<void> deleteTransaction(String transactionId) async {
    await committed((db) => _transactions.record(transactionId).delete(db));
  }

  /// Delete multiple transactions, all or none.
  Future<void> deleteTransactions(List<String> transactionIds) async {
    if (transactionIds.isEmpty) return;
    await committed((db) => _transactions.records(transactionIds).delete(db));
  }

  /// Update an existing transaction. The whole row is replaced, so a field
  /// `toMap` leaves out (a removed receipt) does not survive the edit.
  Future<void> updateTransaction(TransactionModel transaction) async {
    await committed((db) =>
        _transactions.record(transaction.id).put(db, transaction.toMap()));
  }

  /// Partial updates for many rows at once, all or none.
  Future<void> updateMany(Map<String, Map<String, dynamic>> byId) async {
    await committed((db) => db.transaction((txn) async {
          for (final e in byId.entries) {
            await _transactions.record(e.key).update(txn, e.value);
          }
        }));
  }

  /// Delete all transactions for a user in a given category (optionally
  /// scoped to one transaction type).
  Future<void> deleteTransactionsByCategory(String userId, String category,
      [String? type]) async {
    await committed((db) => _transactions.delete(db,
        finder: Finder(
            filter: Filter.and([
          Filter.equals('userId', userId),
          Filter.equals('category', category),
          if (type != null) Filter.equals('type', type),
        ]))));
  }

  /// Re-creates [items] under new ids, all or none (backs the "Undo" after a
  /// delete).
  Future<List<TransactionModel>> restoreMany(
      List<TransactionModel> items) async {
    final rows = [for (final t in items) t.copyWith(id: newLocalId())];
    await _putAll(rows);
    return rows;
  }

  /// Rename category value in all matching transactions for a user
  Future<void> renameCategoryInTransactions({
    required String userId,
    required String oldCategory,
    required String newCategory,
    required String type,
  }) async {
    await committed((db) => _transactions.update(
          db,
          {'category': newCategory},
          finder: Finder(
              filter: Filter.and([
            Filter.equals('userId', userId),
            Filter.equals('type', type),
            Filter.equals('category', oldCategory),
          ])),
        ));
  }

  /// Deletes receipt photos no row points at any more. Rows keep their photo
  /// when deleted so Undo can bring it back, which is why this runs only at
  /// start-up, long after any Undo has expired. Never throws.
  Future<void> sweepOrphanReceipts() async {
    try {
      // Only rows with a photo can keep one alive.
      final records = await _transactions.find(await LocalDb.db,
          finder: Finder(filter: Filter.notNull('receiptUrl')));
      await LocalPhotos.deleteUnreferenced(
        kReceiptsFolder,
        records.map((r) => r.value['receiptUrl']).whereType<String>().toSet(),
      );
    } catch (e) {
      debugPrint('Receipt sweep: $e');
    }
  }

  /// The same for the user's own icons and bank logos: a picture chosen but
  /// not saved, or replaced since, belongs to no record.
  Future<void> sweepOrphanPictures() async {
    try {
      final db = await LocalDb.db;
      final used = <String>{};
      for (final (store, field) in const [
        ('custom_categories', 'icon'),
        ('wallets', 'icon'),
        ('savings_goals', 'icon'),
        ('custom_banks', 'logo'),
      ]) {
        for (final r in await localStore(store).find(db)) {
          if (r.value[field] case final String name) used.add(name);
        }
      }
      await LocalPhotos.deleteUnreferenced(kPicturesFolder, used);
    } catch (e) {
      debugPrint('Picture sweep: $e');
    }
  }
}
