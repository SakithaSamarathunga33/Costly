import 'package:material_symbols_icons/symbols.dart';
import 'dart:async';

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:expense_tracker/widgets/transactions/split_editor.dart';
import 'package:expense_tracker/widgets/inputs/wallet_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/inputs/category_selector.dart';
import 'package:expense_tracker/widgets/transactions/transaction_form.dart';

const _food =
    CategoryOption(name: 'Food', iconKey: 'restaurant', colorValue: 0xFFFF9800);
const _bills = CategoryOption(
    name: 'Bills', iconKey: 'receipt_long', colorValue: 0xFF4CAF50);
const _salary =
    CategoryOption(name: 'Salary', iconKey: 'payments', colorValue: 0xFF4CAF50);

List<CategoryOption> _cats(String type) =>
    type == 'expense' ? [_food, _bills] : [_salary];

Widget _host({
  required Future<bool> Function(TransactionFormResult) onSubmit,
  String type = 'expense',
  bool allowTypeSwitch = false,
  TransactionModel? initial,
  bool receiptsEnabled = false,
  Future<XFile?> Function(ImageSource source)? pickReceipt,
  List<WalletOption> wallets = const [WalletOption(id: 'main', name: 'Main')],
  String? initialWalletId,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: TransactionForm(
        initialType: type,
        submitLabel: 'Save Expense',
        currencySymbol: '\$',
        allowTypeSwitch: allowTypeSwitch,
        initial: initial,
        categoriesFor: _cats,
        onCreateCategory: (t, r) async => true,
        onUpdateCategory: (t, o, r) async => true,
        onDeleteCategory: (t, o) async => true,
        onSubmit: onSubmit,
        receiptsEnabled: receiptsEnabled,
        pickReceipt: pickReceipt,
        wallets: wallets,
        initialWalletId: initialWalletId,
      ),
    ),
  );
}

/// Tall surface so the keypad and Save button are on screen.
Future<void> _tall(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(800, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

/// Types [value] on the on-screen keypad.
Future<void> _keys(WidgetTester tester, String value) async {
  for (final k in value.split('')) {
    await tester.tap(
        find.descendant(of: find.byType(AmountKeypad), matching: find.text(k)));
  }
  await tester.pump();
}

Future<void> _flushToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('empty title and invalid amount show the original toast texts',
      (tester) async {
    await _tall(tester);
    var submitted = false;
    await tester.pumpWidget(_host(onSubmit: (r) async => submitted = true));
    await tester.tap(find.text('Save Expense'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Please enter a title'), findsOneWidget);
    await _flushToast(tester);

    await tester.enterText(
        find.widgetWithText(TextField, 'e.g. Grocery shopping'), 'Lunch');
    await tester.tap(find.text('Save Expense'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Please enter a valid amount'), findsOneWidget);
    expect(submitted, isFalse);
    await _flushToast(tester);
  });

  testWidgets('valid submit passes trimmed fields and the default category',
      (tester) async {
    await _tall(tester);
    TransactionFormResult? got;
    await tester.pumpWidget(_host(onSubmit: (r) async {
      got = r;
      return true;
    }));
    await tester.enterText(
        find.widgetWithText(TextField, 'e.g. Grocery shopping'), '  Lunch ');
    await _keys(tester, '12.5');
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(got!.title, 'Lunch');
    expect(got!.amount, 12.5);
    expect(got!.type, 'expense');
    expect(got!.category, 'Food');
    expect(got!.tags, isEmpty);
  });

  testWidgets('type switch resets category and changes the title hint',
      (tester) async {
    await _tall(tester);
    TransactionFormResult? got;
    await tester.pumpWidget(_host(
        allowTypeSwitch: true,
        onSubmit: (r) async {
          got = r;
          return true;
        }));
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    expect(find.text('e.g. Monthly salary'), findsOneWidget);
    await tester.enterText(
        find.widgetWithText(TextField, 'e.g. Monthly salary'), 'Pay');
    await _keys(tester, '100');
    // With the type toggle on, the button names the type it will save.
    await tester.tap(find.text('Save income'));
    await tester.pump();
    expect(got!.type, 'income');
    expect(got!.category, 'Salary');
  });

  testWidgets('edit mode prefills fields', (tester) async {
    await _tall(tester);
    final tx = TransactionModel(
      id: '1',
      userId: 'u',
      title: 'Rent',
      amount: 500,
      type: 'expense',
      category: 'Bills',
      date: DateTime(2026, 3, 1),
      notes: 'March',
      tags: const ['home'],
    );
    await tester.pumpWidget(_host(initial: tx, onSubmit: (r) async => true));
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('500'), findsOneWidget);
    // Notes and tags start expanded when the transaction already has them.
    expect(find.text('March'), findsOneWidget);
    expect(find.text('#home'), findsOneWidget);
  });

  testWidgets('back with unsaved changes asks to discard', (tester) async {
    await _tall(tester);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(),
                body: TransactionForm(
                  initialType: 'expense',
                  submitLabel: 'Save Expense',
                  currencySymbol: '\$',
                  categoriesFor: _cats,
                  onCreateCategory: (t, r) async => true,
                  onUpdateCategory: (t, o, r) async => true,
                  onDeleteCategory: (t, o) async => true,
                  onSubmit: (r) async => true,
                ),
              ),
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'e.g. Grocery shopping'), 'Lunch');
    await tester
        .pump(); // enterText does not pump; PopScope.canPop updates on the next build
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Save Expense'), findsNothing);
  });

  testWidgets('deleting a custom category confirms, calls back and toasts',
      (tester) async {
    await _tall(tester);
    const custom = CategoryOption(
        name: 'Gym',
        iconKey: 'fitness_center',
        colorValue: 0xFF4CAF50,
        id: 'c1');
    CategoryOption? deleted;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TransactionForm(
          initialType: 'expense',
          submitLabel: 'Save Expense',
          currencySymbol: '\$',
          categoriesFor: (t) => const [_food, custom],
          onCreateCategory: (t, r) async => true,
          onUpdateCategory: (t, o, r) async => true,
          onDeleteCategory: (t, o) async {
            deleted = o;
            return true;
          },
          onSubmit: (r) async => true,
        ),
      ),
    ));
    await tester.longPress(find.text('Gym'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete category'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(deleted?.id, 'c1');
    expect(find.text('"Gym" category deleted'), findsOneWidget);
    await _flushToast(tester);
  });

  Future<void> fill(WidgetTester tester) async {
    await tester.enterText(
        find.widgetWithText(TextField, 'e.g. Grocery shopping'), 'Lunch');
    await _keys(tester, '12.5');
  }

  testWidgets('onSubmit returning false re-enables the button', (tester) async {
    await _tall(tester);
    var calls = 0;
    await tester.pumpWidget(_host(onSubmit: (r) async {
      calls++;
      return false;
    }));
    await fill(tester);
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(calls, 2);
  });

  testWidgets('onSubmit throwing re-enables the button and propagates',
      (tester) async {
    await _tall(tester);
    var calls = 0;
    await tester.pumpWidget(_host(onSubmit: (r) async {
      calls++;
      throw StateError('boom');
    }));
    await fill(tester);
    // The throw escapes _submit as an unhandled async error (onPressed is a
    // VoidCallback), which flutter_test fails on unless a zone handler catches it.
    final errors = <Object>[];
    await runZonedGuarded(() async {
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(errors.single, isA<StateError>());
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
    }, (e, s) => errors.add(e));
    expect(calls, 2);
    expect(errors, hasLength(2));
    expect(errors.last, isA<StateError>());
  });

  testWidgets('successful submit keeps the button busy (no duplicate submit)',
      (tester) async {
    await _tall(tester);
    var calls = 0;
    await tester.pumpWidget(_host(onSubmit: (r) async {
      calls++;
      return true;
    }));
    await fill(tester);
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(CircularProgressIndicator),
        warnIfMissed: false);
    await tester.pump();
    expect(calls, 1);
  });

  TransactionModel gymTx() => TransactionModel(
        id: '2',
        userId: 'u',
        title: 'Class',
        amount: 30,
        type: 'expense',
        category: 'Gym',
        date: DateTime(2026, 3, 1),
      );

  testWidgets('edit keeps a stored category that is missing from the options',
      (tester) async {
    await _tall(tester);
    TransactionFormResult? got;
    await tester.pumpWidget(_host(
        initial: gymTx(),
        onSubmit: (r) async {
          got = r;
          return true;
        }));
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(got!.category, 'Gym');
  });

  testWidgets('edit: choosing another category chip overrides the stored one',
      (tester) async {
    await _tall(tester);
    TransactionFormResult? got;
    await tester.pumpWidget(_host(
        initial: gymTx(),
        onSubmit: (r) async {
          got = r;
          return true;
        }));
    await tester.tap(find.text('Bills'));
    await tester.pump();
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(got!.category, 'Bills');
  });

  group('receipt', () {
    TransactionModel withReceipt() => TransactionModel(
        id: 't',
        userId: 'u',
        title: 'Lunch',
        amount: 12,
        type: 'expense',
        category: 'Food',
        date: DateTime(2026, 9, 1),
        receiptUrl: 'https://r');

    testWidgets('the Receipt pill is hidden when receipts are not configured',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (_) async => true));
      expect(find.text('Receipt'), findsNothing);
    });

    testWidgets('a picked receipt reaches the result', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        receiptsEnabled: true,
        pickReceipt: (_) async =>
            XFile.fromData(Uint8List(4), name: 'r.jpg', path: 'r.jpg'),
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      await tester.enterText(
          find.widgetWithText(TextField, 'e.g. Grocery shopping'), 'Lunch');
      await _keys(tester, '50');
      await tester.tap(find.text('Receipt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from gallery'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.receiptFile!.name, 'r.jpg');
    });

    testWidgets('editing keeps the existing receipt link', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        receiptsEnabled: true,
        initial: withReceipt(),
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.receiptUrl, 'https://r');
      expect(got!.receiptFile, isNull);
    });

    testWidgets('removing the receipt clears the link', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        receiptsEnabled: true,
        initial: withReceipt(),
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      await tester.tap(find.text('Receipt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.receiptUrl, isNull);
    });
  });

  group('split', () {
    testWidgets('cannot save until the parts add up', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(onSubmit: (r) async {
        got = r;
        return true;
      }));
      await tester.enterText(
          find.widgetWithText(TextField, 'e.g. Grocery shopping'), 'Keells');
      await _keys(tester, '5000');
      await tester.tap(find.text('Split'));
      await tester.pumpAndSettle();
      expect(find.byType(SplitEditor), findsOneWidget);

      await tester.enterText(
          find.byKey(const ValueKey('split-amount-0')), '3500');
      await tester.enterText(
          find.byKey(const ValueKey('split-amount-1')), '1000');
      await tester.pump();
      expect(find.text('\$ 500 left to assign'), findsOneWidget);
      await tester.tap(find.text('Save Expense'));
      await _flushToast(tester);
      expect(got, isNull);

      await tester.enterText(
          find.byKey(const ValueKey('split-amount-1')), '1500');
      await tester.pump();
      expect(find.text('Adds up'), findsOneWidget);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.split!.map((p) => p.amount), [3500, 1500]);
      expect(got!.split!.map((p) => p.category), ['Food', 'Bills']);
      expect(got!.category, 'Food');
      await _flushToast(tester);
    });

    testWidgets('switching to income leaves split mode', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        allowTypeSwitch: true,
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      await tester.tap(find.text('Split'));
      await tester.pumpAndSettle();
      expect(find.byType(SplitEditor), findsOneWidget);

      await tester.tap(find.text('Income'));
      await tester.pumpAndSettle();
      expect(find.byType(SplitEditor), findsNothing);
      expect(find.text('Split'), findsNothing);

      await tester.enterText(
          find.widgetWithText(TextField, 'e.g. Monthly salary'), 'Pay');
      await _keys(tester, '100');
      await tester.tap(find.text('Save income'));
      await tester.pump();
      expect(got!.split, isNull);
    });

    testWidgets('split is not offered when editing', (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(
        onSubmit: (_) async => true,
        initial: TransactionModel(
            id: 't',
            userId: 'u',
            title: 'x',
            amount: 1,
            type: 'expense',
            category: 'Food',
            date: DateTime(2026, 9, 1)),
      ));
      expect(find.text('Split'), findsNothing);
    });
  });

  group('wallet', () {
    const two = [
      WalletOption(id: 'main', name: 'Main'),
      WalletOption(id: 'cash', name: 'Cash'),
    ];

    testWidgets(
        'with one wallet there is no wallet pill, and it still saves the wallet',
        (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        initialWalletId: 'main',
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      expect(find.byIcon(Symbols.account_balance_wallet_rounded), findsNothing);
      await tester.enterText(
          find.widgetWithText(TextField, 'e.g. Grocery shopping'), 'Tea');
      await _keys(tester, '50');
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.walletId, 'main');
    });

    testWidgets('with two wallets the pill picks one', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        wallets: two,
        initialWalletId: 'main',
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      expect(find.text('Main'), findsOneWidget);
      await tester.tap(find.text('Main'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cash'));
      await tester.pumpAndSettle();
      expect(find.text('Cash'), findsOneWidget);

      await tester.enterText(
          find.widgetWithText(TextField, 'e.g. Grocery shopping'), 'Tea');
      await _keys(tester, '50');
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.walletId, 'cash');
    });

    testWidgets('editing keeps a stored wallet the pill cannot show',
        (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        initialWalletId: 'cash',
        initial: TransactionModel(
            id: 't',
            userId: 'u',
            title: 'x',
            amount: 1,
            type: 'expense',
            category: 'Food',
            date: DateTime(2026, 9, 1),
            walletId: 'cash'),
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      expect(find.byIcon(Symbols.account_balance_wallet_rounded), findsNothing);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.walletId, 'cash');
    });
  });
}
