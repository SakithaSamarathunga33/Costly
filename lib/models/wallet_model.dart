import '../utils/sms_parser.dart' show kSmsBanks;
import 'custom_bank.dart';

/// A place money sits: cash, a bank account, a card.
class WalletModel {
  const WalletModel({
    required this.id,
    required this.userId,
    required this.name,
    this.icon = 'account_balance',
    this.color = 0xFF9B6BD6,
    this.openingBalance = 0,
    this.isDefault = false,
    required this.createdAt,
    this.bank,
    this.account,
  });

  /// Default for [copyWith]'s `bank` / `account`, so `null` can mean "unlink".
  static const Object keep = Object();

  final String id;
  final String userId;
  final String name;

  /// A `kIconPool` key, like custom categories.
  final String icon;

  /// ARGB at its Midnight value; paint through `AppColors.categoryTone`.
  final int color;

  /// What the wallet held before its first transaction in the app.
  final double openingBalance;

  /// Owns every row with no `walletId`. Created automatically, never deleted.
  final bool isDefault;
  final DateTime createdAt;

  /// The bank this wallet is, drawn as its logo: a `kSmsBanks` key, whose SMS
  /// alerts can be added to it, or a `CustomBank` id. Null for cash.
  final String? bank;

  /// Last digits of the account, to tell two accounts at one bank apart.
  final String? account;

  factory WalletModel.fromMap(Map<String, dynamic> map, String id) =>
      WalletModel(
        id: id,
        userId: (map['userId'] as String?) ?? '',
        name: (map['name'] as String?) ?? '',
        icon: (map['icon'] as String?) ?? 'account_balance',
        color: (map['color'] as num?)?.toInt() ?? 0xFF9B6BD6,
        openingBalance: ((map['openingBalance'] ?? 0) as num).toDouble(),
        isDefault: (map['isDefault'] as bool?) ?? false,
        createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
            DateTime.now(),
        // Unknown banks (a hand-made backup, a bank since removed) read as
        // none, so nothing is ever matched against them.
        bank: switch (map['bank']) {
          final String b when kSmsBanks.containsKey(b) || isCustomBank(b) => b,
          _ => null,
        },
        account: switch (map['account']) {
          final String a when RegExp(r'^\d{1,4}$').hasMatch(a) => a,
          _ => null,
        },
      );

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'name': name,
        'icon': icon,
        'color': color,
        'openingBalance': openingBalance,
        'isDefault': isDefault,
        'createdAt': createdAt.toIso8601String(),
        if (bank != null) 'bank': bank,
        if (account != null) 'account': account,
      };

  WalletModel copyWith({
    String? id,
    String? name,
    String? icon,
    int? color,
    double? openingBalance,
    bool? isDefault,
    Object? bank = keep,
    Object? account = keep,
  }) =>
      WalletModel(
        id: id ?? this.id,
        userId: userId,
        name: name ?? this.name,
        icon: icon ?? this.icon,
        color: color ?? this.color,
        openingBalance: openingBalance ?? this.openingBalance,
        isDefault: isDefault ?? this.isDefault,
        createdAt: createdAt,
        bank: identical(bank, keep) ? this.bank : bank as String?,
        account: identical(account, keep) ? this.account : account as String?,
      );
}
