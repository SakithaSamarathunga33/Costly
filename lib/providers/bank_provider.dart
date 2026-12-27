import 'package:flutter/foundation.dart';

import '../models/custom_bank.dart';
import '../services/database_service.dart';
import '../utils/friendly_error.dart';

/// The banks the user added, for their wallets.
class BankProvider extends ChangeNotifier {
  final LocalStore _store = localStore('custom_banks');

  List<CustomBank> _banks = const [];
  List<CustomBank> get banks => List.unmodifiable(_banks);

  CustomBank? byId(String? id) {
    for (final b in _banks) {
      if (b.id == id) return b;
    }
    return null;
  }

  Future<void> load() async {
    try {
      final records = await _store.find(await LocalDb.db,
          finder: Finder(sortOrders: [SortOrder('name')]));
      final banks = <CustomBank>[];
      for (final r in records) {
        try {
          banks.add(CustomBank.fromMap(r.value, r.key));
        } on FormatException catch (e) {
          debugPrint('Bank ${r.key}: $e'); // one bad record hides only itself
        }
      }
      _banks = banks;
    } catch (e) {
      // Wallets still work; these banks show as a plain bank until next time.
      debugPrint('Banks: ${friendlyError(e, 'load failed')}');
    }
    notifyListeners();
  }

  void clear() {
    _banks = const [];
    notifyListeners();
  }

  /// Adds a bank, or saves over [id].
  Future<CustomBank> save(
      {String? id, required String name, String? logo}) async {
    final bank = CustomBank(
        id: id ?? 'custom_${newLocalId()}', name: name.trim(), logo: logo);
    await committed((db) => _store
        .record(bank.id)
        .put(db, {'userId': kLocalUserId, ...bank.toMap()}));
    _banks = [..._banks.where((b) => b.id != bank.id), bank]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    notifyListeners();
    return bank;
  }

  /// Deletes the bank and unlinks the wallets that used it, together.
  Future<void> delete(String id) async {
    final wallets = localStore('wallets');
    await committed((db) => db.transaction((txn) async {
          final linked = await wallets.find(txn,
              finder: Finder(filter: Filter.equals('bank', id)));
          for (final w in linked) {
            await wallets.record(w.key).update(
                txn, {'bank': FieldValue.delete, 'account': FieldValue.delete});
          }
          await _store.record(id).delete(txn);
        }));
    _banks = _banks.where((b) => b.id != id).toList();
    notifyListeners();
  }
}
