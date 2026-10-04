import '../models/transaction_model.dart';

/// Category names ordered by how often the user booked them, ties broken by
/// the most recent use, then by first appearance. Transfers are ignored.
List<String> usageOrder(Iterable<TransactionModel> txs) {
  final count = <String, int>{};
  final last = <String, DateTime>{};
  for (final t in txs) {
    if (t.isTransfer) continue;
    count[t.category] = (count[t.category] ?? 0) + 1;
    final d = last[t.category];
    if (d == null || t.date.isAfter(d)) last[t.category] = t.date;
  }
  final names = count.keys.toList();
  final index = {for (var i = 0; i < names.length; i++) names[i]: i};
  names.sort((a, b) {
    final c = count[b]!.compareTo(count[a]!);
    if (c != 0) return c;
    final r = last[b]!.compareTo(last[a]!);
    return r != 0 ? r : index[a]!.compareTo(index[b]!);
  });
  return names;
}

/// [items] with those named in [order] first (in that order); the rest keep
/// their stored order, so users with no history see the defaults unchanged.
List<T> orderByUsage<T>(
    List<T> items, String Function(T) nameOf, List<String> order) {
  if (order.isEmpty) return items;
  final rank = {for (var i = 0; i < order.length; i++) order[i]: i};
  final used = items.where((i) => rank.containsKey(nameOf(i))).toList()
    ..sort((a, b) => rank[nameOf(a)]!.compareTo(rank[nameOf(b)]!));
  return [...used, ...items.where((i) => !rank.containsKey(nameOf(i)))];
}

/// The category of the latest [type] row titled [title] (trimmed, any case),
/// so "Uber" again lands on wherever Uber went last time. Null when unknown.
String? categoryForTitle(
    Iterable<TransactionModel> txs, String type, String title) {
  final key = title.trim().toLowerCase();
  if (key.isEmpty) return null;
  TransactionModel? best;
  for (final t in txs) {
    if (t.type != type || t.title.trim().toLowerCase() != key) continue;
    if (best == null || t.date.isAfter(best.date)) best = t;
  }
  return best?.category;
}
