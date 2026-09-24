import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/utils/transaction_search.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel _tx({
  String title = 'Groceries',
  String category = 'Food',
  String notes = '',
  double amount = 1500,
  List<String> tags = const [],
}) =>
    TransactionModel(
      id: 't',
      userId: 'u',
      title: title,
      amount: amount,
      type: 'expense',
      category: category,
      date: DateTime(2026, 9, 1),
      notes: notes,
      tags: tags,
    );

void main() {
  test('matches title, category and notes, ignoring case', () {
    expect(matchesQuery(_tx(title: 'Keells run'), 'keells'), isTrue);
    expect(matchesQuery(_tx(category: 'Transport'), 'TRANS'), isTrue);
    expect(matchesQuery(_tx(notes: 'split with Sam'), 'sam'), isTrue);
    expect(matchesQuery(_tx(), 'rent'), isFalse);
  });

  test('matches tags, with or without the #', () {
    final t = _tx(tags: ['work', 'travel']);
    expect(matchesQuery(t, 'travel'), isTrue);
    expect(matchesQuery(t, '#work'), isTrue);
    expect(matchesQuery(t, '#home'), isFalse);
  });

  test('matches the amount as typed', () {
    expect(matchesQuery(_tx(amount: 1500), '1500'), isTrue);
    expect(matchesQuery(_tx(amount: 1500.5), '1500.50'), isTrue);
    expect(matchesQuery(_tx(amount: 21500), '1500'), isTrue);
    expect(matchesQuery(_tx(amount: 1400), '1500'), isFalse);
  });

  test('ignores thousands separators in the query', () {
    expect(matchesQuery(_tx(amount: 42300), '42,300'), isTrue);
  });

  test('an empty or blank query matches everything', () {
    expect(matchesQuery(_tx(), ''), isTrue);
    expect(matchesQuery(_tx(), '   '), isTrue);
  });
}
