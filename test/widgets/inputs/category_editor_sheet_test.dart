import 'package:expense_tracker/models/custom_bank.dart';
import 'package:expense_tracker/providers/bank_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:provider/provider.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/constants.dart';
import 'package:expense_tracker/widgets/category_icon_picker_grid.dart';
import 'package:expense_tracker/widgets/inputs/category_editor_sheet.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> openSheet(
      WidgetTester tester, void Function(CategoryEditorResult?) onDone,
      {String initialName = ''}) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => onDone(await showCategoryEditorSheet(context,
                initialName: initialName)),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'submit is disabled until a name is entered, then returns the result',
      (tester) async {
    CategoryEditorResult? result;
    await openSheet(tester, (r) => result = r);
    expect(find.text('New category'), findsOneWidget);
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('New category'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '  Pets  ');
    await tester.pump();
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    expect(result!.name, 'Pets');
    expect(result!.colorValue, kColorPool.first);
    expect(result!.iconKey, 'restaurant');
  });

  testWidgets('a taken name shows an error and keeps Save off', (tester) async {
    CategoryEditorResult? result;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => result = await showCategoryEditorSheet(
                context,
                nameTaken: (n) => n.toLowerCase() == 'food'),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'FOOD');
    await tester.pump();
    expect(find.text('You already have a category with this name'),
        findsOneWidget);
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    expect(result, isNull);

    await tester.enterText(find.byType(TextField), 'Pets');
    await tester.pump();
    expect(
        find.text('You already have a category with this name'), findsNothing);
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    expect(result!.name, 'Pets');
  });

  group('wallets', () {
    CategoryEditorResult? result;

    Future<void> openWallet(WidgetTester tester, {String? country}) async {
      result = null;
      tester.view.physicalSize = const Size(1080, 3600);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      LocalDb.useDatabase((await tester.runAsync(() => databaseFactoryMemory
          .openDatabase('b${DateTime.now().microsecondsSinceEpoch}.db')))!);
      final profile = ProfileProvider();
      await tester.runAsync(() => profile.completeSetup(
          name: 'Sam', currency: 'USD', country: country));
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: profile),
          ChangeNotifierProvider(create: (_) => BankProvider()),
          ChangeNotifierProvider(create: (_) => WalletProvider()),
          ChangeNotifierProvider(
              create: (_) => SmsInboxProvider(supported: false)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async => result = await showCategoryEditorSheet(
                    context,
                    title: 'New wallet',
                    submitLabel: 'Add wallet',
                    amountLabel: 'Opening balance',
                    bankLinking: true),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('can link a bank: name fills in, last 4 digits kept',
        (tester) async {
      await openWallet(tester, country: 'LK');
      expect(find.text('Cash / purse'), findsOneWidget);
      await tester.ensureVisible(find.text('Pan Asia Bank'));
      await tester.tap(find.text('Pan Asia Bank'));
      await tester.pumpAndSettle();
      expect(find.text('Account ending (optional)'), findsOneWidget);
      final account = find.byType(TextField).last; // name, balance, account
      await tester.ensureVisible(account);
      await tester.enterText(account, '0012-3456-2435');
      await tester.pump();
      await tester.tap(find.text('Add wallet'));
      await tester.pumpAndSettle();

      expect(result!.name, 'Pan Asia Bank', reason: 'empty name took the bank');
      expect(result!.bank, 'PABC');
      expect(result!.account, '2435');
    });

    testWidgets('outside Sri Lanka offer only banks the user adds',
        (tester) async {
      await openWallet(tester, country: 'US');
      expect(find.text('Pan Asia Bank'), findsNothing);
      await tester.ensureVisible(find.text('Add yours'));
      await tester.tap(find.text('Add yours'));
      await tester.pumpAndSettle();

      // A built-in bank's name cannot be taken.
      final name = find.byType(TextField).last;
      await tester.enterText(name, 'hsbc');
      await tester.pump();
      expect(find.text('This bank is already in the list'), findsOneWidget);
      await tester.enterText(name, 'Chase');
      await tester.pump();
      await tester.tap(find.text('Add bank'));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(find.text('Edit Chase'), findsOneWidget);
      await tester.tap(find.text('Add wallet'));
      await tester.pumpAndSettle();
      expect(result!.name, 'Chase');
      expect(isCustomBank(result!.bank), isTrue);
    });
  });

  testWidgets('categories never show the bank choice', (tester) async {
    await openSheet(tester, (_) {});
    expect(find.text('Cash / purse'), findsNothing);
  });

  testWidgets('icon tiles fill their square cell instead of hugging the glyph',
      (tester) async {
    await openSheet(tester, (_) {});
    final tile = tester.getSize(find
        .descendant(
            of: find.byType(CategoryIconPickerGrid),
            matching: find.byType(AnimatedContainer))
        .at(1));
    expect(tile.height, greaterThan(40));
    expect(tile.height, closeTo(tile.width, 1));
  });

  testWidgets('swatches show the stored vivid colour, not the darker ink',
      (tester) async {
    await openSheet(tester, (_) {});
    final swatches = tester
        .widgetList<Container>(find.byWidgetPredicate((w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).shape == BoxShape.circle))
        .map((c) => (c.decoration as BoxDecoration).color)
        .take(kColorPool.length) // the custom-colour bubble follows
        .toList();
    expect(swatches, [for (final v in kColorPool) Color(v)]);
  });

  testWidgets('the rainbow bubble opens the picker and saves its colour',
      (tester) async {
    CategoryEditorResult? result;
    await openSheet(tester, (r) => result = r, initialName: 'Coffee');
    await tester.tap(find.bySemanticsLabel('Custom colour'));
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.byKey(const ValueKey('hue-bar')));
    await tester.tapAt(Offset(bar.left + bar.width / 3, bar.center.dy));
    await tester.tap(find.text('Use colour'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('^Custom colour')), findsOneWidget);
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    expect(kColorPool, isNot(contains(result!.colorValue)));
    expect(HSVColor.fromColor(Color(result!.colorValue)).hue, closeTo(120, 4));
  });
}
