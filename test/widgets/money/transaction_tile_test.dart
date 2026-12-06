import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/money_text.dart';
import 'package:expense_tracker/widgets/money/shop_logo.dart';
import 'package:expense_tracker/widgets/money/transaction_tile.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('shows title, subtitle, and signed amount; tap fires callback',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TransactionTile(
          title: 'Groceries',
          subtitle: 'Food · Today',
          amount: 24.5,
          type: MoneyType.expense,
          icon: Symbols.fastfood_rounded,
          iconColor: Colors.orange,
          onTap: () => tapped = true,
        ),
      ),
    ));
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Food · Today'), findsOneWidget);
    expect(find.text('− \$ 24.50'), findsOneWidget);
    await tester.tap(find.byType(TransactionTile));
    expect(tapped, isTrue);
  });

  testWidgets('selection mode shows a checkbox', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: const Scaffold(
        body: TransactionTile(
          title: 'Salary',
          subtitle: 'Income · Today',
          amount: 100,
          type: MoneyType.income,
          icon: Symbols.payments_rounded,
          iconColor: Colors.green,
          selectionMode: true,
          selected: true,
        ),
      ),
    ));
    expect(find.byIcon(Symbols.check_circle_rounded), findsOneWidget);
  });

  Widget tile({bool split = false, bool hasReceipt = false}) => MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: TransactionTile(
            title: 'Keells',
            subtitle: 'Food · Today',
            amount: 3500,
            type: MoneyType.expense,
            icon: Symbols.fastfood_rounded,
            iconColor: Colors.orange,
            split: split,
            hasReceipt: hasReceipt,
          ),
        ),
      );

  testWidgets('a split part with a receipt says so', (tester) async {
    await tester.pumpWidget(tile(split: true, hasReceipt: true));
    expect(find.text('Split'), findsOneWidget);
    expect(find.byIcon(Symbols.receipt_long_rounded), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(TransactionTile)).label,
      allOf(contains('split'), contains('has receipt')),
    );
  });

  testWidgets('an ordinary row shows neither mark', (tester) async {
    await tester.pumpWidget(tile());
    expect(find.text('Split'), findsNothing);
    expect(find.byIcon(Symbols.receipt_long_rounded), findsNothing);
  });

  Color amountColour(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).style!.color!;

  testWidgets('an expense amount is soft red, a transfer stays neutral',
      (tester) async {
    Future<void> pump(MoneyType type) => tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: TransactionTile(
              title: 'Groceries',
              subtitle: 'Food · Today',
              amount: 24.5,
              type: type,
              icon: Symbols.fastfood_rounded,
              iconColor: Colors.orange,
            ),
          ),
        ));
    await pump(MoneyType.expense);
    final colors = AppColors.light();
    expect(amountColour(tester, '− \$ 24.50'), colors.expense);
    await pump(MoneyType.transfer);
    expect(
        tester.widgetList<Text>(find.byType(Text)).map((t) => t.style?.color),
        isNot(contains(colors.expense)));
  });

  testWidgets('tags are spoken and each has a Filter action', (tester) async {
    final handle = tester.ensureSemantics();
    final tapped = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TransactionTile(
          title: 'Lunch',
          subtitle: 'Food · Today',
          amount: 10,
          type: MoneyType.expense,
          icon: Symbols.fastfood_rounded,
          iconColor: Colors.orange,
          tags: const ['food', 'work', 'extra'],
          onTagTap: tapped.add,
        ),
      ),
    ));
    final node = tester.getSemantics(find.byType(TransactionTile));
    expect(node.label, contains('tags #food #work'));
    final data = node.getSemanticsData();
    final actions = data.customSemanticsActionIds!
        .map(CustomSemanticsAction.getAction)
        .map((a) => a!.label)
        .toList();
    expect(actions, containsAll(['Filter by #food', 'Filter by #work']));
    expect(actions, isNot(contains('Filter by #extra')));
    handle.dispose();
  });

  testWidgets('a shop logo shows for an expense but not for income',
      (tester) async {
    Future<void> pump(MoneyType type) => tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: TransactionTile(
              title: 'Daraz',
              subtitle: 'Shopping · Today',
              amount: 10,
              type: type,
              icon: Symbols.fastfood_rounded,
              iconColor: Colors.orange,
            ),
          ),
        ));
    await pump(MoneyType.expense);
    expect(find.byType(ShopLogo), findsOneWidget);
    await pump(MoneyType.income);
    expect(find.byType(ShopLogo), findsNothing);
  });
}
