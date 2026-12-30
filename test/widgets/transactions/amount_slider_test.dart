import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/transaction_filters.dart';
import 'package:expense_tracker/widgets/transactions/transaction_filter_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Filters sheet's amount slider moves over [amountSteps], not evenly.
void main() {
  const top = 95000.0;
  final steps = amountSteps(top);
  TransactionFilters? result;

  Future<void> open(WidgetTester tester, TransactionFilters initial) async {
    result = null;
    await tester.binding.setSurfaceSize(const Size(400, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showTransactionFilterSheet(
              context,
              initial: initial,
              categories: const [],
              amountCeiling: top,
              currencySymbol: 'Rs',
              month: DateTime(2026, 12),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  RangeSlider slider(WidgetTester tester) =>
      tester.widget<RangeSlider>(find.byType(RangeSlider));

  Future<void> apply(WidgetTester tester) async {
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
  }

  testWidgets('a step picks its amount, and the label shows that money',
      (tester) async {
    await open(tester, const TransactionFilters());
    expect(find.text('Rs 0 – Rs 95,000'), findsOneWidget);

    slider(tester).onChanged!(RangeValues(
        steps.indexOf(200).toDouble(), steps.indexOf(1500).toDouble()));
    await tester.pump();
    expect(find.text('Rs 200 – Rs 1,500'), findsOneWidget);

    await apply(tester);
    expect((result!.minAmount, result!.maxAmount), (200, 1500));
  });

  testWidgets('dragging a third of the way still picks a small amount',
      (tester) async {
    await open(tester, const TransactionFilters());
    final box = tester.getRect(find.byType(RangeSlider));
    await tester.dragFrom(
        Offset(box.right - 24, box.center.dy), Offset(-box.width * 0.6, 0));
    await tester.pumpAndSettle();
    await apply(tester);
    expect(result!.maxAmount, inExclusiveRange(10, 2000));
  });

  testWidgets('the thumbs open on the saved amounts, and full range clears',
      (tester) async {
    await open(
        tester, const TransactionFilters(minAmount: 100, maxAmount: 1000));
    final s = slider(tester);
    expect(steps[s.values.start.round()], 100);
    expect(steps[s.values.end.round()], 1000);

    s.onChanged!(RangeValues(0, s.max));
    await tester.pump();
    await apply(tester);
    expect(result!.maxAmount, isNull);
    expect(result!.isActive, isFalse);
  });

  testWidgets('a screen reader hears money, not step numbers', (tester) async {
    final handle = tester.ensureSemantics();
    await open(
        tester, const TransactionFilters(minAmount: 100, maxAmount: 1500));

    expect(find.semantics.byValue('Rs 100'), findsOne);
    expect(find.semantics.byValue('Rs 1,500'), findsOne);
    handle.dispose();
  });
}
