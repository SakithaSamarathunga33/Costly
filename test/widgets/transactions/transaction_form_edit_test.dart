import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/app_button.dart';
import 'package:expense_tracker/widgets/feedback/tappable.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/inputs/category_selector.dart';
import 'package:expense_tracker/widgets/layout/app_bottom_sheet.dart';
import 'package:expense_tracker/widgets/inputs/wallet_picker.dart';
import 'package:expense_tracker/widgets/transactions/transaction_form.dart';

const _food =
    CategoryOption(name: 'Food', iconKey: 'restaurant', colorValue: 0xFFFF9800);
const _bills = CategoryOption(
    name: 'Bills', iconKey: 'receipt_long', colorValue: 0xFF4CAF50);
const _salary =
    CategoryOption(name: 'Salary', iconKey: 'payments', colorValue: 0xFF4CAF50);

const _wallets = [
  WalletOption(id: 'main', name: 'Main'),
  WalletOption(id: 'cb', name: 'Commercial Bank'),
  WalletOption(id: 'hnb', name: 'Hatton National Bank'),
  WalletOption(id: 'cash', name: 'Cash'),
];

TransactionModel _tx({
  String title = 'Rent',
  String notes = 'March',
  List<String> tags = const ['home'],
  String? receiptUrl,
}) =>
    TransactionModel(
      id: '1',
      userId: 'u',
      title: title,
      amount: 500,
      type: 'expense',
      category: 'Bills',
      date: DateTime(2026, 3, 1),
      notes: notes,
      tags: tags,
      receiptUrl: receiptUrl,
      walletId: 'cash',
    );

Widget _form({
  TransactionModel? initial,
  Future<bool> Function(TransactionFormResult)? onSubmit,
  List<WalletOption> wallets = _wallets,
  String walletId = 'cash',
  double scale = 1,
}) =>
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!),
      home: Scaffold(
        body: TransactionForm(
          initialType: 'expense',
          submitLabel: 'Save changes',
          currencySymbol: '\$',
          allowTypeSwitch: true,
          initial: initial,
          categoriesFor: (t) => t == 'expense' ? [_food, _bills] : [_salary],
          onCreateCategory: (t, r) async => true,
          onUpdateCategory: (t, o, r) async => true,
          onDeleteCategory: (t, o) async => true,
          onSubmit: onSubmit ?? (_) async => true,
          pickReceipt: (_) async =>
              XFile.fromData(Uint8List(4), name: 'r.jpg', path: 'r.jpg'),
          wallets: wallets,
          initialWalletId: walletId,
        ),
      ),
    );

Future<void> _phone(WidgetTester tester,
    [Size size = const Size(400, 850)]) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

/// Taps the summary line called [name].
Future<void> _line(WidgetTester tester, String name) async {
  final line = find.byKey(ValueKey('edit-$name'));
  await tester.ensureVisible(line);
  await tester.tap(line);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  late TransactionFormResult? got;
  setUp(() => got = null);
  Future<bool> keep(TransactionFormResult r) async {
    got = r;
    return true;
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Save changes'));
    await tester.pump();
  }

  testWidgets('editing opens on a summary of every line, not the number pad',
      (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx(), onSubmit: keep));
    expect(find.byType(AmountKeypad), findsNothing);
    for (final value in [
      'Bills',
      'Cash',
      '1 Mar 2026',
      'Rent',
      'March',
      '#home',
      'Save changes',
    ]) {
      expect(find.text(value), findsOneWidget, reason: value);
    }
    // Saving straight away changes nothing.
    await save(tester);
    expect((got!.amount, got!.category, got!.walletId, got!.title, got!.notes),
        (500, 'Bills', 'cash', 'Rent', 'March'));
    expect(got!.tags, ['home']);
    expect(got!.date, DateTime(2026, 3, 1));
  });

  testWidgets('adding still opens on the amount', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form());
    expect(find.byType(AmountKeypad), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('the amount line edits the amount only', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx(), onSubmit: keep));
    await _line(tester, 'amount');
    expect(find.byType(AmountKeypad), findsOneWidget);
    expect(find.text('Income'), findsNothing);
    expect(find.text('Rent'), findsNothing);
    await tester.tap(find.descendant(
        of: find.byType(AmountKeypad), matching: find.text('5')));
    await _tap(tester, 'Done');
    expect(find.byType(AmountKeypad), findsNothing);
    await save(tester);
    expect(got!.amount, 5005);
    expect(got!.category, 'Bills');
  });

  testWidgets('picking a category returns to the summary', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx(), onSubmit: keep));
    await _line(tester, 'category');
    expect(find.byType(CategorySelector), findsOneWidget);
    // Shops name the transaction, which is the note's line.
    expect(find.text('Shops'), findsNothing);
    await _tap(tester, 'Food');
    expect(find.byType(CategorySelector), findsNothing);
    expect(find.text('Food'), findsOneWidget);
    await save(tester);
    expect(got!.category, 'Food');
    expect(got!.title, 'Rent');
  });

  testWidgets('a title that was only the category follows the new category',
      (tester) async {
    await _phone(tester);
    await tester
        .pumpWidget(_form(initial: _tx(title: 'Bills'), onSubmit: keep));
    await _line(tester, 'category');
    await _tap(tester, 'Food');
    await save(tester);
    expect(got!.title, 'Food');
  });

  testWidgets('back from a line returns to the summary', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx()));
    for (final line in ['amount', 'category']) {
      await _line(tester, line);
      expect(find.text('Save changes'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Save changes'), findsOneWidget, reason: line);
    }
  });

  /// Fills the category editor and saves it.
  Future<void> create(WidgetTester tester, String name) async {
    await tester.enterText(find.byType(TextField).last, name);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final button = find.descendant(
        of: find.byType(AppSheetSurface).last,
        matching: find.byType(AppButton));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('a category made from the grid is picked and closes the step',
      (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx()));
    await _line(tester, 'category');
    await _tap(tester, 'New');
    await create(tester, 'Pets');
    expect(find.byKey(const ValueKey('edit-category')), findsOneWidget);
  });

  testWidgets('a category made under Manage leaves the step where it was',
      (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx()));
    await _line(tester, 'category');
    await _tap(tester, 'Manage');
    await _tap(tester, 'New category');
    await create(tester, 'Pets');
    expect(find.text('Manage categories'), findsOneWidget);
    expect(find.byKey(const ValueKey('edit-category')), findsNothing);
  });

  testWidgets('switching to income resets the category and names the wallet',
      (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx(), onSubmit: keep));
    await _tap(tester, 'Income');
    expect(find.text('Salary'), findsOneWidget);
    expect(find.text('Paid into'), findsOneWidget);
    await save(tester);
    expect((got!.type, got!.category), ('income', 'Salary'));
  });

  testWidgets('back asks to discard only after a real change', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx(title: 'Bills')));
    bool canPop() => tester
        .widgetList(find.byWidgetPredicate((w) => w is PopScope))
        .cast<PopScope>()
        .first
        .canPop;
    expect(canPop(), isTrue);
    for (final line in ['note', 'tags']) {
      await _line(tester, line);
      await _tap(tester, 'Done');
    }
    expect(canPop(), isTrue);
    await _line(tester, 'category');
    await _tap(tester, 'Food');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
  });

  testWidgets('the wallet line opens the wallet list', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx(), onSubmit: keep));
    await _line(tester, 'wallet');
    await _tap(tester, 'Commercial Bank');
    expect(find.text('Commercial Bank'), findsOneWidget);
    await save(tester);
    expect(got!.walletId, 'cb');
  });

  testWidgets('no wallet line with a single wallet', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(
        initial: _tx(), wallets: const [WalletOption(id: 'main', name: 'M')]));
    expect(find.byKey(const ValueKey('edit-wallet')), findsNothing);
  });

  testWidgets('the date line opens its menu', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx(), onSubmit: keep));
    await _line(tester, 'date');
    await _tap(tester, 'Today');
    await save(tester);
    expect(DateUtils.isSameDay(got!.date, DateTime.now()), isTrue);
  });

  testWidgets('note, more details and tags each edit their own text',
      (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx(), onSubmit: keep));
    await _line(tester, 'note');
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Flat');
    await _tap(tester, 'Done');
    await _line(tester, 'details');
    await tester.enterText(find.byType(TextField), 'April');
    await _tap(tester, 'Done');
    await _line(tester, 'tags');
    // Done keeps a tag that was typed but not entered.
    await tester.enterText(find.byType(TextField), 'Flat ');
    await _tap(tester, 'Done');
    expect(find.text('#home #flat'), findsOneWidget);
    await save(tester);
    expect((got!.title, got!.notes), ('Flat', 'April'));
    expect(got!.tags, ['home', 'flat']);
  });

  testWidgets('the receipt line attaches and removes the photo',
      (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
        _form(initial: _tx(receiptUrl: 'https://r'), onSubmit: keep));
    expect(find.text('Attached'), findsOneWidget);
    await _line(tester, 'receipt');
    await _tap(tester, 'Remove');
    expect(find.text('Attached'), findsNothing);
    await _line(tester, 'receipt');
    await _tap(tester, 'Choose from gallery');
    expect(find.text('Attached'), findsOneWidget);
    await save(tester);
    expect(got!.receiptUrl, isNull);
    expect(got!.receiptFile?.name, 'r.jpg');
  });

  testWidgets('Save with no amount opens the amount with the reason',
      (tester) async {
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx(), onSubmit: keep));
    await _line(tester, 'amount');
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.descendant(
          of: find.byType(AmountKeypad), matching: find.byType(Icon)));
      await tester.pump();
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(got, isNull);
    expect(find.byType(AmountKeypad), findsOneWidget);
    expect(find.text('Enter an amount above 0'), findsOneWidget);
  });

  testWidgets('each line reads its name and value as one button',
      (tester) async {
    await _phone(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_form(initial: _tx(notes: '')));
    for (final label in [
      'Category, Bills',
      'Paid from, Cash',
      'Note, Rent',
      'More details, Add',
      'Tags, #home',
      'Receipt, Add',
      'Date, 1 Mar 2026',
    ]) {
      final line = find.bySemanticsLabel(label);
      expect(line, findsOneWidget, reason: label);
      expect(
          tester.getSemantics(line).getSemanticsData().flagsCollection.isButton,
          isTrue,
          reason: label);
    }
    handle.dispose();
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('the summary fits a 360x640 phone at ${scale}x',
        (tester) async {
      await _phone(tester, const Size(360, 640));
      await tester.pumpWidget(_form(
          initial: _tx(
              title: 'A long note about the rent for the flat in March',
              tags: const ['home', 'flat', 'monthly', 'shared']),
          scale: scale));
      expect(tester.takeException(), isNull);
      expect(find.text('Save changes').hitTestable(), findsOneWidget);
      await _line(tester, 'receipt');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('add: the chosen wallet pill is scrolled into view',
      (tester) async {
    await _phone(tester, const Size(360, 800));
    await tester.pumpWidget(_form());
    await tester.tap(find.descendant(
        of: find.byType(AmountKeypad), matching: find.text('5')));
    await tester.pump();
    await _tap(tester, 'Next');
    final pill = tester.getRect(find.text('Cash'));
    expect(pill.right, lessThanOrEqualTo(360));
    expect(pill.left, greaterThanOrEqualTo(0));
    // What the pills mean stays in view beside them.
    expect(
        tester.getRect(find.text('Paid from')).left, greaterThanOrEqualTo(0));
  });

  testWidgets('the wallet list opens with the chosen wallet in view',
      (tester) async {
    await _phone(tester, const Size(360, 500));
    await tester.pumpWidget(_form(
      initial: _tx(),
      walletId: 'w9',
      wallets: [
        for (var i = 0; i < 10; i++) WalletOption(id: 'w$i', name: 'Wallet $i')
      ],
    ));
    await _line(tester, 'wallet');
    expect(find.text('Wallet 9').hitTestable(), findsWidgets);
    expect(tester.getRect(find.text('Wallet 9').last).bottom, lessThan(500));
  });

  testWidgets('returning from a step shows and points out the line just edited',
      (tester) async {
    final focused = <int?>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
        SystemChannels.accessibility, (message) async {
      final event = message! as Map<Object?, Object?>;
      if (event['type'] == 'focus') focused.add(event['nodeId'] as int?);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler(SystemChannels.accessibility, null));
    final handle = tester.ensureSemantics();
    await _phone(tester, const Size(360, 420));
    await tester.pumpWidget(_form(initial: _tx(), scale: 2));
    await _line(tester, 'category');
    await tester.drag(find.byType(CategorySelector), const Offset(0, -400));
    await tester.pumpAndSettle();
    focused.clear();
    await _tap(tester, 'Done');
    expect(find.byKey(const ValueKey('edit-category')).hitTestable(),
        findsOneWidget);
    expect(focused,
        [tester.getSemantics(find.bySemanticsLabel('Category, Bills')).id]);
    handle.dispose();
  });

  testWidgets('with a keyboard, focus comes back to the line just edited',
      (tester) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.automatic);
    await _phone(tester);
    await tester.pumpWidget(_form(initial: _tx()));
    for (final line in ['amount', 'category']) {
      await _line(tester, line);
      await _tap(tester, 'Done');
      expect(
          FocusManager.instance.primaryFocus?.context
              ?.findAncestorWidgetOfExactType<Tappable>()
              ?.key,
          ValueKey('edit-$line'));
    }
  });
}
