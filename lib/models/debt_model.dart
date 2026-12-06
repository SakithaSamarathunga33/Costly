/// Buy-now-pay-later providers offered as presets, shaped like categories so
/// `CategorySelector` and `CategoryIcon` draw them. Name is also the `person`
/// of the plan's debt row, so the existing cards and alerts read naturally.
/// Colours are stored at their Midnight value like every category tone.
/// `logo` is the provider's own mark (from its website), drawn in place of
/// the glyph; `icon` stays as the fallback.
const List<Map<String, dynamic>> kPayLaterProviders = [
  {
    'name': 'Koko',
    'icon': 'shopping_bag',
    'color': 0xFFF472B6, // pink-400
    'logo': 'assets/images/paylater_koko.png',
  },
  {
    'name': 'Mintpay',
    'icon': 'payments',
    'color': 0xFF34D399, // emerald-400
    'logo': 'assets/images/paylater_mintpay.png',
  },
  {
    'name': 'Payzy',
    'icon': 'bolt',
    'color': 0xFF60A5FA, // blue-400
    'logo': 'assets/images/paylater_payzy.png',
  },
];

Map<String, dynamic>? payLaterProvider(String name) {
  for (final p in kPayLaterProviders) {
    if (p['name'] == name) return p;
  }
  return null;
}

class DebtModel {
  final String id;
  final String userId;
  final String name; // description of the debt
  final String person; // creditor or debtor name, or the pay-later provider
  final double totalAmount;
  final double paidAmount;
  final String debtType; // 'owed_by_me' | 'owed_to_me'
  final DateTime? dueDate;
  final String notes;
  final DateTime createdAt;

  /// Pay-later plan: monthly installments starting on [purchaseDate].
  /// 0 for an ordinary debt. Each paid installment is booked as an expense in
  /// [category].
  final int installments;
  final DateTime? purchaseDate;
  final String category;

  DebtModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.person,
    required this.totalAmount,
    this.paidAmount = 0,
    required this.debtType,
    this.dueDate,
    this.notes = '',
    required this.createdAt,
    this.installments = 0,
    this.purchaseDate,
    this.category = 'Shopping',
  });

  /// Left to pay, to the cent: float sums such as 218.31 + 672.37 never leave
  /// a 1e-13 sliver behind.
  double get remainingAmount =>
      ((totalAmount - paidAmount) * 100).round().clamp(0, 1 << 52) / 100;
  double get progressPercent =>
      totalAmount > 0 ? (paidAmount / totalAmount * 100).clamp(0, 100) : 0;
  // Half a cent of slack: money is cents, doubles are not.
  bool get isSettled => paidAmount >= totalAmount - 0.005;

  // ── Pay-later ─────────────────────────────────────────────────────────────

  bool get isPayLater => installments > 0 && purchaseDate != null;

  /// Equal monthly part, to the cent. The last installment takes the rounding
  /// remainder so the plan always closes at exactly [totalAmount].
  double get installmentAmount =>
      installments > 0 ? (totalAmount / installments * 100).round() / 100 : 0;

  /// Whole installments covered by [paidAmount]. Counted in cents: dividing
  /// doubles gave 2.999... for 3 parts of 3999.88 and re-showed the third.
  int get paidInstallments {
    if (installments == 0) return 0;
    if (isSettled) return installments;
    final part = (installmentAmount * 100).round();
    if (part <= 0) return 0;
    return ((paidAmount * 100).round() ~/ part).clamp(0, installments);
  }

  /// What the next "Mark paid" books: the equal part, or the remainder on the
  /// final installment.
  double get nextInstallmentAmount => paidInstallments >= installments - 1
      ? remainingAmount
      : installmentAmount;

  /// Due date of installment [i] (0 = paid at checkout): [purchaseDate] plus
  /// [i] months, clamped to the month's length so the 31st stays month-end.
  DateTime installmentDue(int i) {
    final p = purchaseDate!;
    final lastDay = DateTime(p.year, p.month + i + 1, 0).day;
    return DateTime(p.year, p.month + i, p.day < lastDay ? p.day : lastDay);
  }

  /// Next payment date: the next unpaid installment for a plan, otherwise the
  /// stored [dueDate]. Null when settled or undated.
  DateTime? get nextDue {
    if (!isPayLater) return dueDate;
    if (isSettled) return null;
    return installmentDue(paidInstallments);
  }

  factory DebtModel.fromMap(Map<String, dynamic> map, String id) {
    return DebtModel(
      id: id,
      userId: (map['userId'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      person: (map['person'] as String?) ?? '',
      totalAmount: ((map['totalAmount'] ?? 0) as num).toDouble(),
      paidAmount: ((map['paidAmount'] ?? 0) as num).toDouble(),
      debtType: (map['debtType'] as String?) ?? 'owed_by_me',
      dueDate: DateTime.tryParse(map['dueDate']?.toString() ?? ''),
      notes: (map['notes'] as String?) ?? '',
      createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
          DateTime.now(),
      installments: (map['installments'] as num?)?.toInt() ?? 0,
      purchaseDate: DateTime.tryParse(map['purchaseDate']?.toString() ?? ''),
      category: (map['category'] as String?) ?? 'Shopping',
    );
  }

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'name': name,
        'person': person,
        'totalAmount': totalAmount,
        'paidAmount': paidAmount,
        'debtType': debtType,
        'dueDate': dueDate?.toIso8601String(),
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        if (installments > 0) 'installments': installments,
        if (purchaseDate != null)
          'purchaseDate': purchaseDate!.toIso8601String(),
        if (installments > 0) 'category': category,
      };

  DebtModel copyWith({String? id, double? paidAmount}) => DebtModel(
        id: id ?? this.id,
        userId: userId,
        name: name,
        person: person,
        totalAmount: totalAmount,
        paidAmount: paidAmount ?? this.paidAmount,
        debtType: debtType,
        dueDate: dueDate,
        notes: notes,
        createdAt: createdAt,
        installments: installments,
        purchaseDate: purchaseDate,
        category: category,
      );
}
