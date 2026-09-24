import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/wallet_model.dart';
import 'database_service.dart';

class WalletService {
  // A getter, not a field: a test fake can then extend this class without
  // a Firebase app.
  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('wallets');

  Future<List<WalletModel>> getAll(String userId) async {
    final snap = await _col.where('userId', isEqualTo: userId).get();
    final list =
        snap.docs.map((d) => WalletModel.fromMap(d.data(), d.id)).toList();
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  /// A wallet with an id set is written at that id (`set` is idempotent), so
  /// the default wallet can never be created twice.
  Future<WalletModel> add(WalletModel wallet) async {
    final ref = wallet.id.isEmpty ? _col.doc() : _col.doc(wallet.id);
    final w = wallet.copyWith(id: ref.id);
    await committed(ref.set(w.toMap()));
    return w;
  }

  Future<void> update(WalletModel wallet) async {
    await committed(_col.doc(wallet.id).update({
      'name': wallet.name,
      'icon': wallet.icon,
      'color': wallet.color,
      'openingBalance': wallet.openingBalance,
      'isDefault': wallet.isDefault,
    }));
  }

  Future<void> delete(String id) async {
    await committed(_col.doc(id).delete());
  }
}
