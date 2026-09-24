import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/services/wallet_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// In-memory wallets; what `add` stores is what `getAll` returns next time.
class _FakeService extends WalletService {
  final stored = <WalletModel>[];
  var _next = 0;
  var getAllCalls = 0;
  bool fail = false;

  @override
  Future<List<WalletModel>> getAll(String userId) async {
    getAllCalls++;
    if (fail) throw Exception('permission-denied');
    return List.of(stored);
  }

  @override
  Future<WalletModel> add(WalletModel wallet) async {
    final saved = wallet.copyWith(id: 'w${_next++}');
    stored.add(saved);
    return saved;
  }

  @override
  Future<void> update(WalletModel wallet) async {
    final i = stored.indexWhere((w) => w.id == wallet.id);
    stored[i] = wallet;
  }

  @override
  Future<void> delete(String id) async => stored.removeWhere((w) => w.id == id);
}

void main() {
  late _FakeService service;
  late WalletProvider p;

  setUp(() {
    service = _FakeService();
    p = WalletProvider(service: service);
  });

  test('an account with no wallets gets a default "Main" wallet, once',
      () async {
    await p.fetch('u1');
    expect(p.wallets.map((w) => w.name), ['Main']);
    expect(p.defaultWallet.isDefault, isTrue);
    expect(p.hasMany, isFalse);

    await p.fetch('u1');
    expect(service.stored.length, 1);
  });

  test('adding a wallet keeps Main as the default', () async {
    await p.fetch('u1');
    await p.add(
        userId: 'u1',
        name: 'Cash',
        icon: 'payments',
        color: 1,
        openingBalance: 500);
    expect(p.hasMany, isTrue);
    expect(p.defaultWallet.name, 'Main');
    expect(p.byId(p.wallets.last.id)?.openingBalance, 500);
    expect(p.totalOpeningBalance, 500);
  });

  test('the default wallet cannot be deleted', () async {
    await p.fetch('u1');
    final error = await p.delete(p.defaultWallet.id, rowCount: 0);
    expect(error, isNotNull);
    expect(p.wallets.length, 1);
  });

  test('a wallet with rows cannot be deleted; an empty one can', () async {
    await p.fetch('u1');
    await p.add(
        userId: 'u1',
        name: 'Cash',
        icon: 'payments',
        color: 1,
        openingBalance: 0);
    final cash = p.wallets.last.id;
    expect(await p.delete(cash, rowCount: 3), contains('3'));
    expect(p.wallets.length, 2);
    expect(await p.delete(cash, rowCount: 0), isNull);
    expect(p.wallets.length, 1);
  });

  test('clear() forgets the wallets on logout', () async {
    await p.fetch('u1');
    p.clear();
    expect(p.wallets, isEmpty);
  });

  test('a failed fetch keeps the list, records the error and creates nothing',
      () async {
    service.fail = true;
    await p.fetch('u1');
    expect(p.wallets, isEmpty);
    expect(p.error, isNotNull);
    expect(service.stored, isEmpty);
  });

  test('ensureLoaded fetches only when nothing is loaded', () async {
    await p.ensureLoaded('u1');
    expect(service.getAllCalls, 1);
    await p.ensureLoaded('u1');
    expect(service.getAllCalls, 1);
    p.clear();
    await p.ensureLoaded('u1');
    expect(service.getAllCalls, 2);
    expect(p.wallets.map((w) => w.name), ['Main']);
  });
}
