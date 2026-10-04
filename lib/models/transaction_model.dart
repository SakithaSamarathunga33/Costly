import 'package:cloud_firestore/cloud_firestore.dart';

/// Transaction model for both expenses and income
class TransactionModel {
  final String id;
  final String userId;
  final String title;
  final double amount;
  final String type; // 'expense' or 'income'
  final String category;
  final DateTime date;
  final String notes;
  final List<String> tags;

  /// Public Cloudinary link to a receipt photo; null when none.
  final String? receiptUrl;

  /// Shared by the parts of one split bill; null for an ordinary row.
  final String? splitId;

  /// Wallet the money left (or arrived in, for income). Null means the
  /// account's default wallet; rows from before wallets existed have none.
  final String? walletId;

  /// Transfers only: the wallet the money went to.
  final String? toWalletId;

  bool get isTransfer => type == 'transfer';

  /// How the row moves the app total: income adds, expense subtracts, and a
  /// transfer is zero because the money only changed wallets.
  double get signedAmount => switch (type) {
        'income' => amount,
        'transfer' => 0,
        _ => -amount,
      };

  TransactionModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.amount,
    required this.type,
    required this.category,
    required this.date,
    this.notes = '',
    this.tags = const [],
    this.receiptUrl,
    this.splitId,
    this.walletId,
    this.toWalletId,
  });

  /// Default for [copyWith]'s `receiptUrl`, so `null` can mean "remove".
  static const Object keep = Object();

  // Convert from Firestore document
  factory TransactionModel.fromMap(Map<String, dynamic> map, String id) {
    return TransactionModel(
      id: id,
      userId: (map['userId'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      amount: ((map['amount'] ?? 0) as num).toDouble(),
      type: (map['type'] as String?) ?? 'expense',
      category: (map['category'] as String?) ?? 'Other',
      date: map['date'] is Timestamp
          ? (map['date'] as Timestamp).toDate()
          : DateTime.tryParse(map['date']?.toString() ?? '') ?? DateTime.now(),
      notes: (map['notes'] as String?) ?? '',
      tags: List<String>.from((map['tags'] as Iterable<dynamic>?) ?? []),
      receiptUrl: map['receiptUrl'] as String?,
      splitId: map['splitId'] as String?,
      walletId: map['walletId'] as String?,
      toWalletId: map['toWalletId'] as String?,
    );
  }

  // Convert to Firestore document
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'title': title,
      'amount': amount,
      'type': type,
      'category': category,
      'date': Timestamp.fromDate(date),
      'notes': notes,
      'tags': tags,
      if (receiptUrl != null) 'receiptUrl': receiptUrl,
      if (splitId != null) 'splitId': splitId,
      if (walletId != null) 'walletId': walletId,
      if (toWalletId != null) 'toWalletId': toWalletId,
    };
  }

  TransactionModel copyWith({
    String? id,
    String? userId,
    String? title,
    double? amount,
    String? type,
    String? category,
    DateTime? date,
    String? notes,
    List<String>? tags,
    Object? receiptUrl = keep,
    String? walletId,
    String? toWalletId,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      category: category ?? this.category,
      date: date ?? this.date,
      notes: notes ?? this.notes,
      tags: tags ?? this.tags,
      receiptUrl:
          identical(receiptUrl, keep) ? this.receiptUrl : receiptUrl as String?,
      splitId: splitId,
      walletId: walletId ?? this.walletId,
      toWalletId: toWalletId ?? this.toWalletId,
    );
  }
}
