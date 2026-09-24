import 'package:cloud_firestore/cloud_firestore.dart';
import 'database_service.dart';
import '../models/transaction_model.dart';
import '../utils/split.dart';

/// Service handling transaction CRUD operations with Cloud Firestore.
class TransactionService {
  // Late so a test double can extend this without a Firebase app.
  late final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _transactions =>
      _firestore.collection('transactions');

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

    final docRef = _transactions.doc();

    final transaction = TransactionModel(
      id: docRef.id,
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

    await committed(docRef.set(transaction.toMap()));
    return transaction;
  }

  /// Saves one bill split across categories as linked expense rows in a
  /// single batch. Every row shares a new `splitId` plus the bill's title,
  /// date, notes, tags and receipt.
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
    final splitId = _transactions.doc().id;
    final batch = _firestore.batch();
    final rows = <TransactionModel>[];
    for (final part in parts) {
      final ref = _transactions.doc();
      final row = TransactionModel(
        id: ref.id,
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
      );
      batch.set(ref, row.toMap());
      rows.add(row);
    }
    await committed(batch.commit());
    return rows;
  }

  /// Get all transactions for a user, sorted by newest first
  Future<List<TransactionModel>> getTransactions(String userId) async {
    final snapshot =
        await _transactions.where('userId', isEqualTo: userId).get();

    final list = snapshot.docs
        .map((doc) => TransactionModel.fromMap(doc.data(), doc.id))
        .toList();
    // Sort in Dart to avoid requiring a Firestore composite index
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  /// Get recent transactions (last 5)
  Future<List<TransactionModel>> getRecentTransactions(String userId) async {
    final snapshot =
        await _transactions.where('userId', isEqualTo: userId).get();

    final list = snapshot.docs
        .map((doc) => TransactionModel.fromMap(doc.data(), doc.id))
        .toList();
    // Sort in Dart and take latest 5
    list.sort((a, b) => b.date.compareTo(a.date));
    return list.take(5).toList();
  }

  /// Delete a transaction
  Future<void> deleteTransaction(String transactionId) async {
    await committed(_transactions.doc(transactionId).delete());
  }

  /// Delete multiple transactions (batched for Firestore limits).
  Future<void> deleteTransactions(List<String> transactionIds) async {
    if (transactionIds.isEmpty) return;
    for (var i = 0; i < transactionIds.length; i += 450) {
      final batch = _firestore.batch();
      for (final id in transactionIds.skip(i).take(450)) {
        batch.delete(_transactions.doc(id));
      }
      await committed(batch.commit());
    }
  }

  /// Update an existing transaction
  Future<void> updateTransaction(TransactionModel transaction) async {
    await committed(
        _transactions.doc(transaction.id).update(updateMap(transaction)));
  }

  /// Fields an edit writes. A removed receipt deletes the field rather than
  /// leaving the old link behind.
  static Map<String, dynamic> updateMap(TransactionModel t) => {
        'title': t.title,
        'amount': t.amount,
        'type': t.type,
        'category': t.category,
        'date': Timestamp.fromDate(t.date),
        'notes': t.notes,
        'tags': t.tags,
        'receiptUrl': t.receiptUrl ?? FieldValue.delete(),
        // Null means the default wallet; the field is dropped, not written.
        'walletId': t.walletId ?? FieldValue.delete(),
        'toWalletId': t.toWalletId ?? FieldValue.delete(),
      };

  /// Partial updates for many rows at once, batched for Firestore limits.
  Future<void> updateMany(Map<String, Map<String, dynamic>> byId) async {
    final entries = byId.entries.toList();
    for (var i = 0; i < entries.length; i += 450) {
      final batch = _firestore.batch();
      for (final e in entries.skip(i).take(450)) {
        batch.update(_transactions.doc(e.key), e.value);
      }
      await committed(batch.commit());
    }
  }

  /// Delete all transactions for a user in a given category (optionally
  /// scoped to one transaction type).
  Future<void> deleteTransactionsByCategory(String userId, String category,
      [String? type]) async {
    var query = _transactions
        .where('userId', isEqualTo: userId)
        .where('category', isEqualTo: category);
    if (type != null) query = query.where('type', isEqualTo: type);
    final snapshot = await query.get();
    final batch = _firestore.batch();
    for (var doc in snapshot.docs) {
      batch.delete(doc.reference);
    }
    await committed(batch.commit());
  }

  /// Rename category value in all matching transactions for a user
  Future<void> renameCategoryInTransactions({
    required String userId,
    required String oldCategory,
    required String newCategory,
    required String type,
  }) async {
    final snapshot = await _transactions
        .where('userId', isEqualTo: userId)
        .where('type', isEqualTo: type)
        .where('category', isEqualTo: oldCategory)
        .get();

    for (int i = 0; i < snapshot.docs.length; i += 450) {
      final batch = _firestore.batch();
      final chunk = snapshot.docs.skip(i).take(450);
      for (final doc in chunk) {
        batch.update(doc.reference, {'category': newCategory});
      }
      await committed(batch.commit());
    }
  }

  /// Get total income for a user
  Future<double> getTotalIncome(String userId) async {
    final snapshot = await _transactions
        .where('userId', isEqualTo: userId)
        .where('type', isEqualTo: 'income')
        .get();

    double total = 0;
    for (var doc in snapshot.docs) {
      total += (doc.data()['amount'] as num).toDouble();
    }
    return total;
  }

  /// Get total expenses for a user
  Future<double> getTotalExpenses(String userId) async {
    final snapshot = await _transactions
        .where('userId', isEqualTo: userId)
        .where('type', isEqualTo: 'expense')
        .get();

    double total = 0;
    for (var doc in snapshot.docs) {
      total += (doc.data()['amount'] as num).toDouble();
    }
    return total;
  }
}
