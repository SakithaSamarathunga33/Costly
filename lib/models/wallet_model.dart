import 'package:cloud_firestore/cloud_firestore.dart';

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
  });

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

  factory WalletModel.fromMap(Map<String, dynamic> map, String id) =>
      WalletModel(
        id: id,
        userId: (map['userId'] as String?) ?? '',
        name: (map['name'] as String?) ?? '',
        icon: (map['icon'] as String?) ?? 'account_balance',
        color: (map['color'] as num?)?.toInt() ?? 0xFF9B6BD6,
        openingBalance: ((map['openingBalance'] ?? 0) as num).toDouble(),
        isDefault: (map['isDefault'] as bool?) ?? false,
        createdAt: map['createdAt'] is Timestamp
            ? (map['createdAt'] as Timestamp).toDate()
            : DateTime.now(),
      );

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'name': name,
        'icon': icon,
        'color': color,
        'openingBalance': openingBalance,
        'isDefault': isDefault,
        'createdAt': Timestamp.fromDate(createdAt),
      };

  WalletModel copyWith({
    String? id,
    String? name,
    String? icon,
    int? color,
    double? openingBalance,
    bool? isDefault,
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
      );
}
