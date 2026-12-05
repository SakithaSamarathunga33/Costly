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
    final saved =
        wallet.id.isEmpty ? wallet.copyWith(id: 'w${_next++}') : wallet;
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

  test('the default has a fixed id, so a racing second create is a no-op',
      () async {
    await p.fetch('u1');
    expect(p.defaultWallet.id, 'u1_main');
    // A second device that read an empty list writes the same doc.
    await service.add(p.defaultWallet);
    expect(service.stored.map((w) => w.id).toSet().length, 1);
  });

  test('two defaults from older data heal to one, the oldest', () async {
    service.stored.addAll([
      WalletModel(
          id: 'a',
          userId: 'u1',
          name: 'Main',
          isDefault: true,
          createdAt: DateTime(2026, 1, 1)),
      WalletModel(
          id: 'b',
          userId: 'u1',
          name: 'Main',
          isDefault: true,
          createdAt: DateTime(2026, 2, 1)),
    ]);
    await p.fetch('u1');
    expect(p.defaultWallet.id, 'a');
    expect(p.wallets.where((w) => w.isDefault).length, 1);
    expect(service.stored.firstWhere((w) => w.id == 'b').isDefault, isFalse);
    expect(await p.delete('b'), isNull);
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

  test('the last wallet cannot be deleted', () async {
    await p.fetch('u1');
    expect(p.deleteTarget(p.defaultWallet.id), isNull);
    expect(await p.delete(p.defaultWallet.id), isNotNull);
    expect(p.wallets.length, 1);
  });

  test('deleting a wallet sends its rows to the default', () async {
    await p.fetch('u1');
    await p.add(
        userId: 'u1',
        name: 'Cash',
        icon: 'payments',
        color: 1,
        openingBalance: 0);
    final cash = p.wallets.last.id;
    expect(p.deleteTarget(cash)?.id, p.defaultWallet.id);
    expect(await p.delete(cash), isNull);
    expect(p.wallets.length, 1);
  });

  test('deleting the default promotes the next wallet', () async {
    await p.fetch('u1');
    await p.add(
        userId: 'u1',
        name: 'Cash',
        icon: 'payments',
        color: 1,
        openingBalance: 0);
    final main = p.defaultWallet.id;
    final cash = p.wallets.last.id;
    expect(p.deleteTarget(main)?.id, cash);
    expect(await p.delete(main), isNull);
    expect(p.wallets.single.id, cash);
    expect(p.defaultWallet.isDefault, isTrue);
    expect(service.stored.single.isDefault, isTrue);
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

  test(
      'defaultWallet does not throw before wallets load or after a failed fetch',
      () async {
    expect(p.hasDefault, isFalse);
    expect(p.defaultWallet.name, 'Main');
    service.fail = true;
    await p.fetch('u1');
    expect(p.error, isNotNull);
    expect(p.defaultWallet.isDefault, isTrue);
    expect(p.byId(null), isNull);
  });

  group('wallet limit', () {
    Future<void> addN(int n) async {
      for (var i = 0; i < n; i++) {
        await p.add(
            userId: 'u1',
            name: 'W$i',
            icon: 'payments',
            color: 1,
            openingBalance: 0);
      }
    }

    test('adding stops at kMaxWallets, counting the default', () async {
      await p.fetch('u1');
      await addN(kMaxWallets - 1);
      expect(p.wallets.length, kMaxWallets);
      expect(p.canAdd, isFalse);
      await expectLater(
          p.add(
              userId: 'u1',
              name: 'One too many',
              icon: 'payments',
              color: 1,
              openingBalance: 0),
          throwsA(isA<WalletLimitException>()));
      expect(service.stored.length, kMaxWallets, reason: 'nothing written');
    });

    test('deleting one makes room again', () async {
      await p.fetch('u1');
      await addN(kMaxWallets - 1);
      await service.delete(p.wallets.last.id);
      await p.fetch('u1');
      expect(p.canAdd, isTrue);
    });
  });
}
