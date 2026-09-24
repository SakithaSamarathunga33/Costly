import '../models/transaction_model.dart';

/// Whether [t] matches the Activity search box.
///
/// Words match title, category, notes and tags (a leading `#` is optional).
/// A number matches amounts containing it as typed, so `1500` finds 1500,
/// 1500.50 and 21500; thousands separators in the query are ignored.
bool matchesQuery(TransactionModel t, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;

  final word = q.startsWith('#') ? q.substring(1) : q;
  if (t.title.toLowerCase().contains(q) ||
      t.category.toLowerCase().contains(q) ||
      t.notes.toLowerCase().contains(q) ||
      t.tags.any((tag) => tag.toLowerCase().contains(word))) {
    return true;
  }

  final number = q.replaceAll(',', '');
  if (double.tryParse(number) == null) return false;
  final whole = t.amount == t.amount.roundToDouble();
  return t.amount.toStringAsFixed(2).contains(number) ||
      (whole && t.amount.toStringAsFixed(0).contains(number));
}
