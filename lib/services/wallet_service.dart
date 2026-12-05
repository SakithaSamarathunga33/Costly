import '../models/wallet_model.dart';
import 'database_service.dart';

class WalletService {
  final LocalStore _store = localStore('wallets');

  Future<List<WalletModel>> getAll(String userId) async {
    final records =
        await _store.find(await LocalDb.db, finder: forUser(userId));
    final list =
        records.map((r) => WalletModel.fromMap(r.value, r.key)).toList();
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  /// A wallet with an id set is written at that id (`put` is idempotent), so
  /// the default wallet can never be created twice.
  Future<WalletModel> add(WalletModel wallet) async {
    final w = wallet.id.isEmpty ? wallet.copyWith(id: newLocalId()) : wallet;
    await committed((db) => _store.record(w.id).put(db, w.toMap()));
    return w;
  }

  Future<void> update(WalletModel wallet) async {
    await committed((db) => _store.record(wallet.id).update(db, {
          'name': wallet.name,
          'icon': wallet.icon,
          'color': wallet.color,
          'openingBalance': wallet.openingBalance,
          'isDefault': wallet.isDefault,
          'bank': wallet.bank,
          'account': wallet.account,
        }));
  }

  Future<void> delete(String id) async {
    await committed((db) => _store.record(id).delete(db));
  }
}
