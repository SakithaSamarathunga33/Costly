import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/transaction_grouping.dart';
import 'package:expense_tracker/widgets/transactions/transaction_grouped_sliver.dart';
import 'package:material_symbols_icons/symbols.dart';

TransactionModel _tx(String id, String type, double amount, DateTime d, {List<String> tags = const []}) =>
    TransactionModel(id: id, userId: 'u', title: 'T-$id', amount: amount, type: type,
        category: 'Food', date: d, tags: tags);

Widget _host(List<TransactionModel> txs, {
  Set<String> selected = const {},
  bool selectionMode = false,
  ValueChanged<TransactionModel>? onTap,
  ValueChanged<TransactionModel>? onLongPress,
  ValueChanged<TransactionModel>? onSwipe,
  Future<bool> Function(TransactionModel)? confirmSwipe,
  ValueChanged<String>? onTag,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: CustomScrollView(slivers: [
        ...transactionGroupSlivers(
          groups: groupByDay(txs),
          currencySymbol: '\$',
          customCategories: const [],
          selectedIds: selected,
          selectionMode: selectionMode,
          useRelativeDayLabels: false,
          onTap: onTap ?? (_) {},
          onLongPress: onLongPress ?? (_) {},
          onSwipeDelete: onSwipe ?? (_) {},
          confirmSwipeDelete: confirmSwipe,
          onTagTap: onTag,
        ),
      ]),
    ),
  );
}

void main() {
  final txs = [
    _tx('a', 'expense', 30, DateTime(2026, 3, 14, 18), tags: const ['work']),
    _tx('b', 'income', 100, DateTime(2026, 3, 13, 9)),
  ];

  testWidgets('renders a header per day and a tile per transaction', (tester) async {
    await tester.pumpWidget(_host(txs));
    expect(find.text('14 MARCH'), findsOneWidget);
    expect(find.text('13 MARCH'), findsOneWidget);
    expect(find.text('T-a'), findsOneWidget);
    expect(find.text('T-b'), findsOneWidget);
  });

  testWidgets('tap, long-press and tag tap are reported', (tester) async {
    TransactionModel? tapped, pressed;
    String? tag;
    await tester.pumpWidget(_host(txs, onTap: (t) => tapped = t, onLongPress: (t) => pressed = t, onTag: (t) => tag = t));
    await tester.tap(find.text('T-a'));
    expect(tapped?.id, 'a');
    await tester.longPress(find.text('T-b'));
    expect(pressed?.id, 'b');
    await tester.tap(find.text('#work'));
    expect(tag, 'work');
  });

  testWidgets('swipe deletes when not selecting, not while selecting', (tester) async {
    TransactionModel? swiped;
    await tester.pumpWidget(_host(txs, onSwipe: (t) => swiped = t));
    await tester.drag(find.text('T-a'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(swiped?.id, 'a');

    swiped = null;
    await tester.pumpWidget(_host(txs, selectionMode: true, selected: {'b'}, onSwipe: (t) => swiped = t));
    await tester.drag(find.text('T-b'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(swiped, isNull);
    expect(find.byIcon(Symbols.check_circle_rounded), findsOneWidget);
    expect(find.byIcon(Symbols.radio_button_unchecked_rounded), findsOneWidget);
  });

  testWidgets('a swipe the confirm step cancels keeps the row', (tester) async {
    TransactionModel? swiped;
    TransactionModel? asked;
    await tester.pumpWidget(_host(
      txs,
      onSwipe: (t) => swiped = t,
      confirmSwipe: (t) async {
        asked = t;
        return false;
      },
    ));
    await tester.drag(find.text('T-a'), const Offset(-600, 0));
    await tester.pumpAndSettle();

    expect(asked?.id, 'a');
    expect(swiped, isNull);
    expect(find.text('T-a'), findsOneWidget);
  });
}
