import 'package:flutter/material.dart';

import '../models/wallet_model.dart';
import '../services/wallet_service.dart';
import '../utils/friendly_error.dart';

/// Most wallets an account can hold, the default included: enough for cash,
/// a few bank accounts and cards, and few enough that every picker and the
/// Wallets screen stay one short list.
const int kMaxWallets = 10;

/// Thrown by [WalletProvider.add] at [kMaxWallets].
class WalletLimitException implements Exception {
  const WalletLimitException();

  @override
  String toString() => 'You can have up to $kMaxWallets wallets';
}

/// The account's wallets. Every account has at least one: the default,
/// created on first fetch, which owns every row with no `walletId`.
class WalletProvider extends ChangeNotifier {
  WalletProvider({WalletService? service})
      : _service = service ?? WalletService();

  final WalletService _service;
  List<WalletModel> _wallets = [];
  bool _isLoading = false;
  String? _error;

  List<WalletModel> get wallets => List.unmodifiable(_wallets);
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// More than the default: the wallet pill, filter and Home card appear.
  bool get hasMany => _wallets.length > 1;

  /// Below [kMaxWallets]. A restored backup may hold more; nothing is
  /// dropped, only adding stops.
  bool get canAdd => _wallets.length < kMaxWallets;

  /// The default wallet, created by [fetch] when missing. Before that (or
  /// after a failed fetch) a placeholder with an empty id stands in, so a
  /// screen that builds early shows "Main" instead of throwing; check
  /// [hasDefault] where the difference matters.
  WalletModel get defaultWallet => _wallets.isEmpty
      ? WalletModel(
          id: '',
          userId: '',
          name: 'Main',
          isDefault: true,
          createdAt: DateTime.fromMillisecondsSinceEpoch(0))
      : _wallets.firstWhere((w) => w.isDefault, orElse: () => _wallets.first);

  bool get hasDefault => _wallets.isNotEmpty;

  WalletModel? byId(String? id) {
    if (id == null) return _wallets.isEmpty ? null : defaultWallet;
    for (final w in _wallets) {
      if (w.id == id) return w;
    }
    return null;
  }

  /// Added to lifetime income − expenses to give the app total.
  double get totalOpeningBalance =>
      _wallets.fold(0.0, (s, w) => s + w.openingBalance);

  /// Fetches when nothing is loaded yet (a fresh session, or after logout),
  /// so screens can call it on every visit without refetching.
  Future<void> ensureLoaded(String userId) async {
    if (_wallets.isNotEmpty || _isLoading) return;
    await fetch(userId);
  }

  Future<void> fetch(String userId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final loaded = await _service.getAll(userId);
      if (loaded.isEmpty) {
        // The default is only created after a successful read: a failed
        // read must not add a second "Main" next to the real one. Its id is
        // fixed, so two devices racing on a fresh account write one doc.
        loaded.add(await _service.add(WalletModel(
          id: defaultWalletId(userId),
          userId: userId,
          name: 'Main',
          isDefault: true,
          createdAt: DateTime.now(),
        )));
      }
      // Accounts from before the fixed id could end up with two defaults,
      // each claiming every unassigned row. Keep the oldest; demote the rest
      // so they show only their own rows and can be deleted from Wallets.
      var seen = false;
      for (var i = 0; i < loaded.length; i++) {
        if (!loaded[i].isDefault) continue;
        if (!seen) {
          seen = true;
          continue;
        }
        loaded[i] = loaded[i].copyWith(isDefault: false);
        await _service.update(loaded[i]);
      }
      _wallets = loaded;
    } catch (e) {
      _error = friendlyError(e, "Couldn't load wallets");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> add({
    required String userId,
    required String name,
    required String icon,
    required int color,
    required double openingBalance,
    String? bank,
    String? account,
  }) async {
    if (!canAdd) throw const WalletLimitException();
    final saved = await _service.add(WalletModel(
      bank: bank,
      account: account,
      id: '',
      userId: userId,
      name: name,
      icon: icon,
      color: color,
      openingBalance: openingBalance,
      createdAt: DateTime.now(),
    ));
    _wallets.add(saved);
    notifyListeners();
  }

  Future<void> update(WalletModel wallet) async {
    await _service.update(wallet);
    final i = _wallets.indexWhere((w) => w.id == wallet.id);
    if (i != -1) _wallets[i] = wallet;
    notifyListeners();
  }

  /// Where the rows of wallet [id] go when it is deleted: the default, or
  /// the oldest other wallet when [id] is the default itself. Null when it is
  /// the only wallet, which cannot be deleted.
  WalletModel? deleteTarget(String id) {
    final wallet = byId(id);
    if (wallet == null || _wallets.length < 2) return null;
    if (!wallet.isDefault) return defaultWallet;
    return _wallets.firstWhere((w) => w.id != id);
  }

  /// Deletes a wallet. Move its rows with [deleteTarget] first. Deleting the
  /// default promotes that target, so the unassigned rows follow it. Returns
  /// the reason when refused.
  Future<String?> delete(String id) async {
    final wallet = byId(id);
    if (wallet == null) return null;
    final target = deleteTarget(id);
    if (target == null) return 'Add another wallet first';
    try {
      final promoted =
          wallet.isDefault ? target.copyWith(isDefault: true) : null;
      if (promoted != null) await _service.update(promoted);
      await _service.delete(id);
      // Local state follows the writes, never leads them.
      if (promoted != null) {
        _wallets[_wallets.indexWhere((w) => w.id == target.id)] = promoted;
      }
      _wallets.removeWhere((w) => w.id == id);
      return null;
    } catch (e) {
      return friendlyError(e, "Couldn't delete the wallet");
    } finally {
      notifyListeners();
    }
  }

  static String defaultWalletId(String userId) => '${userId}_main';

  /// Logout: the next account starts from its own fetch.
  void clear() {
    _wallets = [];
    notifyListeners();
  }
}
