class RecurringTransactionModel {
  final String id;
  final String userId;
  final String title;
  final double amount;
  final String type; // 'expense' or 'income'
  final String category;
  final String notes;
  final String frequency; // 'daily', 'weekly', 'monthly'
  final DateTime nextDueDate;
  final bool isActive;
  final DateTime? endDate; // null = no end

  /// Day of the month a monthly template belongs to. Kept apart from
  /// [nextDueDate] because a short month clamps that date (31 Jan -> 28 Feb)
  /// and the template must return to the 31st afterwards.
  final int anchorDay;

  /// Wallet the generated rows belong to; null means the default wallet.
  final String? walletId;

  RecurringTransactionModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.amount,
    required this.type,
    required this.category,
    this.notes = '',
    required this.frequency,
    required this.nextDueDate,
    this.isActive = true,
    this.endDate,
    int? anchorDay,
    this.walletId,
  }) : anchorDay = anchorDay ?? nextDueDate.day;

  factory RecurringTransactionModel.fromMap(
      Map<String, dynamic> map, String id) {
    return RecurringTransactionModel(
      id: id,
      userId: (map['userId'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      amount: ((map['amount'] ?? 0) as num).toDouble(),
      type: (map['type'] as String?) ?? 'expense',
      category: (map['category'] as String?) ?? 'Other',
      notes: (map['notes'] as String?) ?? '',
      frequency: (map['frequency'] as String?) ?? 'monthly',
      nextDueDate: DateTime.tryParse(map['nextDueDate']?.toString() ?? '') ??
          DateTime.now(),
      isActive: (map['isActive'] as bool?) ?? true,
      endDate: DateTime.tryParse(map['endDate']?.toString() ?? ''),
      // Absent on templates saved before the field existed.
      anchorDay: (map['anchorDay'] as num?)?.toInt(),
      walletId: map['walletId'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{
      'userId': userId,
      'title': title,
      'amount': amount,
      'type': type,
      'category': category,
      'notes': notes,
      'frequency': frequency,
      'nextDueDate': nextDueDate.toIso8601String(),
      'isActive': isActive,
      'anchorDay': anchorDay,
      if (walletId != null) 'walletId': walletId,
    };
    if (endDate != null) m['endDate'] = endDate!.toIso8601String();
    return m;
  }

  RecurringTransactionModel copyWith({
    String? title,
    double? amount,
    String? type,
    String? category,
    String? notes,
    String? frequency,
    DateTime? nextDueDate,
    bool? isActive,
    Object? endDate = _sentinel,
    int? anchorDay,
    String? walletId,
  }) =>
      RecurringTransactionModel(
        id: id,
        userId: userId,
        title: title ?? this.title,
        amount: amount ?? this.amount,
        type: type ?? this.type,
        category: category ?? this.category,
        notes: notes ?? this.notes,
        frequency: frequency ?? this.frequency,
        nextDueDate: nextDueDate ?? this.nextDueDate,
        isActive: isActive ?? this.isActive,
        endDate:
            identical(endDate, _sentinel) ? this.endDate : endDate as DateTime?,
        anchorDay: anchorDay ?? this.anchorDay,
        walletId: walletId ?? this.walletId,
      );

  static const Object _sentinel = Object();

  /// Calculate the next due date after [from] based on frequency.
  ///
  /// Monthly steps land on [anchorDay], clamped to the length of the month, so
  /// the 31st goes 31 Jan -> 28 Feb -> 31 Mar instead of spilling into March.
  DateTime nextAfter(DateTime from) {
    switch (frequency) {
      // Calendar days, not a 24h Duration: across a DST change a midnight
      // date would land on 23:00 the day before.
      case 'daily':
        return _plusDays(from, 1);
      case 'weekly':
        return _plusDays(from, 7);
      case 'monthly':
      default:
        // Day 0 of the month after next is the last day of next month.
        final lastDay = DateTime(from.year, from.month + 2, 0).day;
        return DateTime(from.year, from.month + 1,
            anchorDay < lastDay ? anchorDay : lastDay, from.hour, from.minute);
    }
  }

  static DateTime _plusDays(DateTime d, int n) =>
      DateTime(d.year, d.month, d.day + n, d.hour, d.minute, d.second);

  /// Id of the transaction a template books for [date]. Fixed per template and
  /// day, so booking the same date twice (a crash before `nextDueDate` was
  /// saved, two devices) overwrites one row instead of adding a duplicate.
  static String rowId(String templateId, DateTime date) =>
      '${templateId}_${date.year.toString().padLeft(4, '0')}'
      '${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';

  /// Every due date from [nextDueDate] up to and including today, stopping at
  /// [endDate]. Empty when nothing is due yet. Stops after [limit] dates, so a
  /// template with a very old start date cannot build a list that fills memory.
  List<DateTime> dueDatesUntil(DateTime now, {int? limit}) {
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final end = endDate == null
        ? tomorrow
        : DateTime(endDate!.year, endDate!.month, endDate!.day + 1);
    final last = end.isBefore(tomorrow) ? end : tomorrow;
    final dates = <DateTime>[];
    for (var d = nextDueDate;
        d.isBefore(last) && (limit == null || dates.length < limit);
        d = nextAfter(d)) {
      dates.add(d);
    }
    return dates;
  }
}
