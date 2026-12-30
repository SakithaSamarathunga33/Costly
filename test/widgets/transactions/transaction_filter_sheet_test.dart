import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/app_button.dart';
import 'package:expense_tracker/widgets/inputs/filter_chip_row.dart';
import 'package:expense_tracker/widgets/inputs/wallet_picker.dart';
import 'package:expense_tracker/widgets/transactions/transaction_filter_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _categories = [
  'Bills',
  'Education',
  'Entertainment',
  'Food',
  'Health',
  'Salary',
  'Shopping',
  'Transport',
  'Other',
];

const _initial = TransactionFilters(categories: {'Food'}, walletIds: {'a'});

void main() {
  /// Opens the sheet; the returned list gets its result when it closes.
  Future<List<TransactionFilters?>> open(
    WidgetTester tester, {
    Size size = const Size(360, 640),
    double textScale = 1,
    List<String> categories = _categories,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final results = <TransactionFilters?>[];
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(await showTransactionFilterSheet(
              context,
              initial: _initial,
              categories: categories,
              amountCeiling: 100000,
              currencySymbol: 'Rs',
              month: DateTime(2026, 12),
              wallets: const [
                WalletOption(id: 'a', name: 'Main'),
                WalletOption(id: 'b', name: 'Cash'),
              ],
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return results;
  }

  Finder chip(String label) => find.widgetWithText(AppFilterChip, label);

  testWidgets('category and wallet chips flow side by side from the left',
      (tester) async {
    await open(tester);

    final bills = tester.getRect(chip('Bills'));
    final education = tester.getRect(chip('Education'));
    expect(education.top, bills.top);
    expect(education.left, greaterThan(bills.right));
    expect(bills.left, lessThan(30));

    final main = tester.getRect(chip('Main'));
    final cash = tester.getRect(chip('Cash'));
    expect(cash.top, main.top);
    expect(cash.left, greaterThan(main.right));
  });

  testWidgets('"+N more" sits in the flow and shows the rest', (tester) async {
    await open(tester);

    final more = find.ancestor(
        of: find.text('+2 more'), matching: find.byType(ConstrainedBox));
    expect(tester.getSize(more.first).width, lessThan(200));

    await tester.tap(find.text('+2 more'));
    await tester.pumpAndSettle();
    expect(chip('Transport'), findsOneWidget);
    expect(chip('Other'), findsOneWidget);
  });

  for (final (size, scale) in [
    (const Size(360, 640), 1.0),
    (const Size(360, 640), 2.0),
    (const Size(640, 360), 1.0),
  ]) {
    testWidgets('Reset and Apply stay in view at $size, ${scale}x text',
        (tester) async {
      await open(tester, size: size, textScale: scale);

      void expectPinned() {
        for (final label in ['Reset', 'Apply filters']) {
          expect(find.widgetWithText(AppButton, label).hitTestable(),
              findsOneWidget);
        }
      }

      expectPinned();
      final before = tester.getRect(find.widgetWithText(AppButton, 'Reset'));
      await tester.drag(
          find.byType(SingleChildScrollView).first, const Offset(0, -200));
      await tester.pumpAndSettle();
      expectPinned();
      expect(tester.getRect(find.widgetWithText(AppButton, 'Reset')), before);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Apply returns the picked chips', (tester) async {
    final results = await open(tester);
    await tester.tap(chip('Bills'));
    await tester.tap(chip('Food'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();

    expect(results.single!.categories, {'Bills'});
    expect(results.single!.walletIds, {'a'});
  });

  testWidgets('Reset clears the sheet and keeps it open', (tester) async {
    final results = await open(tester);
    expect(find.text('2 active'), findsOneWidget);

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(find.text('0 active'), findsOneWidget);
    expect(results, isEmpty);

    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(results.single!.isActive, isFalse);
  });

  testWidgets('a long category name at 2x text stays inside its chip',
      (tester) async {
    await open(tester,
        textScale: 2,
        categories: ['Subscriptions and memberships for the family']);
    final name = find.text('Subscriptions and memberships for the family');
    expect(tester.takeException(), isNull);
    final pill =
        find.ancestor(of: name, matching: find.byType(AnimatedContainer));
    expect(tester.getSize(pill.first).height,
        greaterThanOrEqualTo(tester.getSize(name).height));
  });

  testWidgets('button labels are not cut at 2x text', (tester) async {
    // The test font's square glyphs are far wider than the real ones.
    await tester.runAsync(() => (FontLoader('Inter')
          ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf')))
        .load());
    await open(tester, textScale: 2);
    for (final label in ['Reset', 'Apply filters']) {
      final text = tester.renderObject<RenderParagraph>(find.descendant(
          of: find.text(label), matching: find.byType(RichText)));
      expect(text.didExceedMaxLines, isFalse, reason: label);
      expect(text.size.width,
          greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity)),
          reason: label);
    }
  });

  testWidgets('Apply clears a three-button navigation bar', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 48);
    tester.view.viewPadding = const FakeViewPadding(bottom: 48);
    await open(tester);
    final apply =
        tester.getRect(find.widgetWithText(AppButton, 'Apply filters'));
    expect(apply.bottom, lessThan(640 - 48));
  });

  testWidgets('Tab goes through every choice before Reset and Apply',
      (tester) async {
    await open(tester);
    final order = <String>[];
    for (var i = 0; i < 40; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final context = FocusManager.instance.primaryFocus!.context!;
      final button = context.findAncestorWidgetOfExactType<AppButton>();
      final chip = context.findAncestorWidgetOfExactType<AppFilterChip>();
      order.add(button?.label ?? chip?.label ?? '');
      if (button?.label == 'Apply filters') break;
    }
    expect(order.last, 'Apply filters');
    expect(order[order.length - 2], 'Reset');
    expect(order.indexOf('Custom'), inExclusiveRange(-1, order.length - 2));
    expect(order.where((l) => l == 'Reset'), hasLength(1));
  });

  testWidgets('the slider reads money and the count announces changes',
      (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
    expect(slider.semanticFormatterCallback?.call(slider.max),
        contains('100,000'));
    expect(
        tester.getSemantics(find.text('2 active')).flagsCollection.isLiveRegion,
        isTrue);
    handle.dispose();
  });
}
