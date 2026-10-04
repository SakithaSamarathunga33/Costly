import 'package:cloud_firestore/cloud_firestore.dart';
import 'database_service.dart';
import '../models/recurring_transaction_model.dart';
import '../models/transaction_model.dart';

class RecurringTransactionService {
  // A getter, not a field, so a test fake can extend this without Firebase.
  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('recurring_transactions');

  Future<List<RecurringTransactionModel>> getAll(String userId) async {
    final snap = await _col.where('userId', isEqualTo: userId).get();
    return snap.docs
        .map((d) => RecurringTransactionModel.fromMap(d.data(), d.id))
        .toList();
  }

  Future<RecurringTransactionModel> add(RecurringTransactionModel model) async {
    final ref = _col.doc();
    final withId = RecurringTransactionModel(
      id: ref.id,
      userId: model.userId,
      title: model.title,
      amount: model.amount,
      type: model.type,
      category: model.category,
      notes: model.notes,
      frequency: model.frequency,
      nextDueDate: model.nextDueDate,
      isActive: model.isActive,
      endDate: model.endDate,
      anchorDay: model.anchorDay,
      walletId: model.walletId,
    );
    await committed(ref.set(withId.toMap()));
    return withId;
  }

  Future<void> update(RecurringTransactionModel model) async {
    await committed(_col.doc(model.id).set(model.toMap()));
  }

  /// Books [rows] (ids from [RecurringTransactionModel.rowId]) and saves the
  /// advanced [template] together. Rows go in chunks of 450 with the template
  /// in the last one, so a failure part-way leaves `nextDueDate` unmoved and
  /// the re-run overwrites the same ids.
  Future<void> bookAndAdvance(
      RecurringTransactionModel template, List<TransactionModel> rows) async {
    final tx = FirebaseFirestore.instance.collection('transactions');
    var i = 0;
    do {
      final batch = FirebaseFirestore.instance.batch();
      final chunk = rows.skip(i).take(449).toList();
      for (final r in chunk) {
        batch.set(tx.doc(r.id), r.toMap());
      }
      i += chunk.length;
      if (i >= rows.length) batch.set(_col.doc(template.id), template.toMap());
      await committed(batch.commit());
    } while (i < rows.length);
  }

  Future<void> delete(String id) async {
    await committed(_col.doc(id).delete());
  }
}
