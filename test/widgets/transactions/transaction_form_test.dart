import 'package:expense_tracker/widgets/layout/moon_disc.dart';
import 'dart:ui' show Tristate;

import 'package:material_symbols_icons/symbols.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:expense_tracker/widgets/app_animations.dart';
import 'package:expense_tracker/widgets/feedback/tappable.dart';
import 'package:image_picker/image_picker.dart';
import 'package:expense_tracker/widgets/transactions/split_editor.dart';
import 'package:expense_tracker/widgets/inputs/wallet_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/fx_rates.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  Future<XFile?> Function(ImageSource source)? pickReceipt,
  List<WalletOption> wallets = const [WalletOption(id: 'main', name: 'Main')],
  double scale = 1,
  List<String> recent = const [],
  String? initialWalletId,
  ({double limit, double spent})? monthBudget,
  String? Function(String type, String title)? guessCategory,
  TransactionModel? draft,
  ForeignCharge? foreign,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!),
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
        pickReceipt: pickReceipt,
        wallets: wallets,
        initialWalletId: initialWalletId,
        monthBudget: monthBudget,
        recentCategories: recent,
        guessCategory: guessCategory,
        draft: draft,
        foreign: foreign,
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

/// Amount step to category step.
Future<void> _next(WidgetTester tester) async {
  await tester.tap(find.text('Next'));
  await tester.pumpAndSettle();
}

/// The category step's summary chip goes back to the amount.
Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel(RegExp('^Change amount')));
  await tester.pumpAndSettle();
}

Future<void> _openDetails(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('details-button')));
  await tester.pumpAndSettle();
}

Future<void> _done(WidgetTester tester) async {
  await tester.tap(find.text('Done'));
  await tester.pumpAndSettle();
}

/// Types the optional title into the inline "Add a note" field.
Future<void> _title(WidgetTester tester, String value) async {
  await tester.enterText(
      find.widgetWithText(TextField, 'Add a note (optional)'), value);
  await tester.pump();
}

/// Opens the date pill's menu and picks [item].
Future<void> _pickDateItem(WidgetTester tester, String item) async {
  await tester.ensureVisible(find.text('Today'));
  await tester.tap(find.text('Today'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item).last);
  await tester.pumpAndSettle();
}

Future<void> _flushToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 4));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('Next with no amount shakes the figure', (tester) async {
    await _tall(tester);
    await tester.pumpWidget(_host(onSubmit: (_) async => true));
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    final shaken = tester
        .widgetList<Transform>(find.descendant(
            of: find.byType(AmountInput), matching: find.byType(Transform)))
        .any((t) => t.transform.getTranslation().x != 0);
    expect(shaken, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('a refused key shows why under the figure', (tester) async {
    await _tall(tester);
    await tester.pumpWidget(_host(onSubmit: (_) async => true));
    await _keys(tester, '1.25');
    await _keys(tester, '9');
    expect(find.text('Up to 2 decimals'), findsOneWidget);
    await tester.tap(find.byIcon(Symbols.backspace_rounded));
    await tester.pump();
    expect(find.text('Up to 2 decimals'), findsNothing);
  });

  testWidgets(
      'an empty amount shows an inline error; an empty title is allowed',
      (tester) async {
    await _tall(tester);
    TransactionFormResult? got;
    await tester.pumpWidget(_host(onSubmit: (r) async {
      got = r;
      return true;
    }));
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text('Enter an amount above 0'), findsOneWidget);
    expect(find.text('Food'), findsNothing);

    await _keys(tester, '7');
    expect(find.text('Enter an amount above 0'), findsNothing);
    await _next(tester);
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    // No title typed: the category name stands in.
    expect(got!.title, 'Food');
  });

  testWidgets('valid submit passes trimmed fields and the default category',
      (tester) async {
    await _tall(tester);
    TransactionFormResult? got;
    await tester.pumpWidget(_host(onSubmit: (r) async {
      got = r;
      return true;
    }));
    await _title(tester, '  Lunch ');
    await _keys(tester, '12.5');
    await _next(tester);
    await tester.tap(find.text('Save Expense'));
    await tester.pump();
    expect(got!.title, 'Lunch');
    expect(got!.amount, 12.5);
    expect(got!.type, 'expense');
    expect(got!.category, 'Food');
    expect(got!.tags, isEmpty);
  });

  testWidgets('type switch resets category and names the type on Save',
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
    await _title(tester, 'Pay');
    await _keys(tester, '100');
    await _next(tester);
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
    // Editing opens on step 1: amount, note, date and details.
    expect(find.text('500'), findsOneWidget);
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('1 Mar 2026'), findsOneWidget);
    // Notes and tags count on the Details button and show in its sheet.
    expect(find.bySemanticsLabel('Details, 2 added'), findsOneWidget);
    await _openDetails(tester);
    expect(find.text('March'), findsOneWidget);
    expect(find.text('#home'), findsOneWidget);
    await _done(tester);
    // The category is one step on.
    expect(find.text('Bills'), findsNothing);
    await _next(tester);
    expect(find.text('Bills'), findsOneWidget);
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
    await _title(tester, 'Lunch');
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
          usageCount: (t, o) => 3,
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
    await _keys(tester, '5');
    await _next(tester);
    await tester.longPress(find.text('Gym'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete category?'), findsOneWidget);
    expect(
        find.textContaining('3 transactions will be deleted'), findsOneWidget);
    expect(find.textContaining('This cannot be undone'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(deleted?.id, 'c1');
    expect(find.text('"Gym" category deleted'), findsOneWidget);
    await _flushToast(tester);
  });

  testWidgets('a new category cannot reuse a name, in any case',
      (tester) async {
    await _tall(tester);
    var created = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: TransactionForm(
          initialType: 'expense',
          submitLabel: 'Save Expense',
          currencySymbol: '\$',
          categoriesFor: _cats,
          onCreateCategory: (t, r) async {
            created++;
            return true;
          },
          onUpdateCategory: (t, o, r) async => true,
          onDeleteCategory: (t, o) async => true,
          onSubmit: (r) async => true,
        ),
      ),
    ));
    await _keys(tester, '5');
    await _next(tester);
    await tester.tap(find.text('New').first);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, ' bills ');
    await tester.pump();

    expect(find.text('You already have a category with this name'),
        findsOneWidget);
    await tester.tap(find.text('Add category'));
    await tester.pumpAndSettle();
    expect(created, 0);
  });

  testWidgets('Manage lists custom categories with edit and delete rows',
      (tester) async {
    await _tall(tester);
    const custom = CategoryOption(
        name: 'Gym',
        iconKey: 'fitness_center',
        colorValue: 0xFF4CAF50,
        id: 'c1');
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
          onDeleteCategory: (t, o) async => true,
          onSubmit: (r) async => true,
        ),
      ),
    ));
    await _keys(tester, '5');
    await _next(tester);
    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();
    expect(find.text('Manage categories'), findsOneWidget);
    expect(find.byTooltip('Edit Gym'), findsOneWidget);
    expect(find.byTooltip('Delete Gym'), findsOneWidget);
    // Built-in categories are not listed for editing.
    expect(find.byTooltip('Edit Food'), findsNothing);
  });

  Future<void> fill(WidgetTester tester) async {
    await _title(tester, 'Lunch');
    await _keys(tester, '12.5');
    await _next(tester);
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
    await _next(tester);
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
    await _next(tester);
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

    testWidgets('the header Scan button attaches a camera photo',
        (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      ImageSource? source;
      await tester.pumpWidget(_host(
        pickReceipt: (s) async {
          source = s;
          return XFile.fromData(Uint8List(4), name: 'r.jpg', path: 'r.jpg');
        },
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      TransactionForm.scanRequested.value = true;
      await tester.pumpAndSettle();
      expect(source, ImageSource.camera);
      expect(TransactionForm.scanRequested.value, isFalse);
      await _keys(tester, '5');
      await _next(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.receiptFile?.name, 'r.jpg');
      await _flushToast(tester);
    });

    testWidgets('a picked receipt reaches the result', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        pickReceipt: (_) async =>
            XFile.fromData(Uint8List(4), name: 'r.jpg', path: 'r.jpg'),
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      await _title(tester, 'Lunch');
      await _keys(tester, '50');
      await _openDetails(tester);
      await tester.tap(find.text('Receipt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose from gallery'));
      await tester.pumpAndSettle();
      await _done(tester);
      await _next(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.receiptFile!.name, 'r.jpg');
    });

    testWidgets('editing keeps the existing receipt link', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        initial: withReceipt(),
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      await _next(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.receiptUrl, 'https://r');
      expect(got!.receiptFile, isNull);
    });

    testWidgets('removing the receipt clears the link', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        initial: withReceipt(),
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      await _openDetails(tester);
      await tester.tap(find.text('Receipt'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      await _done(tester);
      await _next(tester);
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
      await _title(tester, 'Keells');
      await _keys(tester, '5000');
      await _openDetails(tester);
      await tester.tap(find.text('Split this bill'));
      await tester.pumpAndSettle();
      // The split editor takes the category grid's place on step 2.
      expect(find.byType(SplitEditor), findsNothing);
      await _next(tester);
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

    testWidgets('typed parts survive going back to step 1 and returning',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (r) async => true));
      await _title(tester, 'Keells');
      await _keys(tester, '5000');
      await _openDetails(tester);
      await tester.tap(find.text('Split this bill'));
      await tester.pumpAndSettle();
      await _next(tester);
      await tester.enterText(
          find.byKey(const ValueKey('split-amount-0')), '3500');
      await tester.enterText(
          find.byKey(const ValueKey('split-amount-1')), '1000');
      await tester.pump();

      await _back(tester);
      await _next(tester);

      expect(find.text('3500'), findsOneWidget);
      expect(find.text('1000'), findsOneWidget);
      expect(find.text('\$ 500 left to assign'), findsOneWidget);
    });

    testWidgets('a part keeps at most two decimals', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(onSubmit: (r) async {
        got = r;
        return true;
      }));
      await _keys(tester, '100');
      await _openDetails(tester);
      await tester.tap(find.text('Split this bill'));
      await tester.pumpAndSettle();
      await _next(tester);

      await tester.enterText(
          find.byKey(const ValueKey('split-amount-0')), '33.339');
      await tester.enterText(
          find.byKey(const ValueKey('split-amount-1')), '66.671');
      await tester.pump();

      expect(find.text('33.33'), findsOneWidget);
      expect(find.text('66.67'), findsOneWidget);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.split!.map((p) => p.amount), [33.33, 66.67]);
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
      await _keys(tester, '100');
      await _openDetails(tester);
      await tester.tap(find.text('Split this bill'));
      await tester.pumpAndSettle();
      await _next(tester);
      expect(find.byType(SplitEditor), findsOneWidget);

      await _back(tester);
      await tester.tap(find.text('Income'));
      await tester.pumpAndSettle();
      await _openDetails(tester);
      expect(find.text('Split this bill'), findsNothing);
      await _done(tester);
      await _title(tester, 'Pay');
      await _next(tester);
      expect(find.byType(SplitEditor), findsNothing);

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
      await _openDetails(tester);
      expect(find.text('Split this bill'), findsNothing);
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
      await _title(tester, 'Tea');
      await _keys(tester, '50');
      await _next(tester);
      expect(find.byIcon(Symbols.account_balance_wallet_rounded), findsNothing);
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
      await _title(tester, 'Tea');
      await _keys(tester, '50');
      await _next(tester);
      expect(find.text('Main'), findsOneWidget);
      await tester.tap(find.text('Main'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cash'));
      await tester.pumpAndSettle();
      expect(find.text('Cash'), findsOneWidget);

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
      await _next(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.walletId, 'cash');
    });
  });

  group('details sheet', () {
    testWidgets('badge counts notes and tags; Done keeps them in the result',
        (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(onSubmit: (r) async {
        got = r;
        return true;
      }));
      await _keys(tester, '9');
      expect(find.bySemanticsLabel('Add details'), findsOneWidget);
      await _openDetails(tester);
      await tester.enterText(
          find.widgetWithText(TextField, 'Add additional details…'),
          'for work');
      await tester.pump();
      await _done(tester);
      expect(find.bySemanticsLabel('Details, 1 added'), findsOneWidget);

      await _openDetails(tester);
      await tester.enterText(find.byType(TextField).at(2), 'trip');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await _done(tester);
      expect(find.bySemanticsLabel('Details, 2 added'), findsOneWidget);
      expect(find.text('Done'), findsNothing);

      await _next(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.notes, 'for work');
      expect(got!.tags, ['trip']);
    });

    testWidgets('Split this bill turns split mode on and closes the sheet',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (_) async => true));
      await _keys(tester, '5');
      await _openDetails(tester);
      await tester.tap(find.text('Split this bill'));
      await tester.pumpAndSettle();
      expect(find.text('Done'), findsNothing);
      expect(find.bySemanticsLabel('Details, 1 added'), findsOneWidget);
      await _next(tester);
      expect(find.byType(SplitEditor), findsOneWidget);
      await _back(tester);
      await _openDetails(tester);
      expect(find.text('Split bill · edit'), findsOneWidget);
      await tester.tap(find.text('Turn off split'));
      await tester.pumpAndSettle();
      await _done(tester);
      await _next(tester);
      expect(find.byType(SplitEditor), findsNothing);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('no overflow with the sheet open and keyboard at ${scale}x',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester
            .pumpWidget(_host(scale: scale, onSubmit: (_) async => true));
        // Keypad stays hit-testable with the Details button floating.
        for (final k in ['7', '0']) {
          expect(
              find
                  .descendant(
                      of: find.byType(AmountKeypad), matching: find.text(k))
                  .hitTestable(),
              findsOneWidget);
        }
        await _openDetails(tester);
        tester.view.viewInsets = const FakeViewPadding(bottom: 270);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Done').hitTestable(), findsOneWidget);
      });
    }
  });

  group('compact layout', () {
    Future<void> small(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
    }

    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('keypad rows are on screen at ${scale}x on 360x640',
          (tester) async {
        await small(tester);
        await tester
            .pumpWidget(_host(scale: scale, onSubmit: (_) async => true));
        expect(tester.takeException(), isNull);
        for (final k in ['7', '8', '9', '0', '.']) {
          final key = find
              .descendant(of: find.byType(AmountKeypad), matching: find.text(k))
              .hitTestable();
          expect(key, findsOneWidget, reason: 'key $k at ${scale}x');
        }
        expect(find.byIcon(Symbols.backspace_rounded).hitTestable(),
            findsOneWidget);
        expect(find.text('Next').hitTestable(), findsOneWidget);
        final row = tester.getSize(find
            .descendant(of: find.byType(AmountKeypad), matching: find.text('7'))
            .first);
        expect(row.height, greaterThan(0));
        // Rows keep the 48dp touch target; only the gaps close.
        expect(tester.getSize(find.byType(AmountKeypad)).height,
            greaterThanOrEqualTo(4 * 48 + 3 * 4));
      });
    }

    testWidgets(
        'date choice sets the date; editing an old date picks Pick date',
        (tester) async {
      await small(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(onSubmit: (r) async {
        got = r;
        return true;
      }));
      await _keys(tester, '5');
      await _pickDateItem(tester, 'Yesterday');
      await _next(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      final y = DateTime.now().subtract(const Duration(days: 1));
      expect(DateUtils.isSameDay(got!.date, y), isTrue);
    });

    testWidgets('Pick date opens the picker and shows the chosen day',
        (tester) async {
      await small(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(onSubmit: (r) async {
        got = r;
        return true;
      }));
      await _keys(tester, '5');
      await _pickDateItem(tester, 'Pick date');
      await tester.tap(find
          .descendant(of: find.byType(Dialog), matching: find.text('1'))
          .first);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Pick date'), findsNothing);
      await _next(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.date.day, 1);
    });

    testWidgets('an old transaction preselects the picked date',
        (tester) async {
      await small(tester);
      await tester.pumpWidget(_host(
        onSubmit: (_) async => true,
        initial: TransactionModel(
            id: 't',
            userId: 'u',
            title: 'x',
            amount: 1,
            type: 'expense',
            category: 'Food',
            date: DateTime(2026, 3, 1)),
      ));
      expect(find.text('1 Mar 2026'), findsOneWidget);
    });

    testWidgets('recent categories lead the grid and the first is the default',
        (tester) async {
      await small(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        recent: const ['Bills'],
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      await _keys(tester, '5');
      await _next(tester);
      // Bills leads the grid, so it is the default.
      expect(tester.getCenter(find.text('Bills')).dx,
          lessThan(tester.getCenter(find.text('Food')).dx));
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.category, 'Bills');
    });
  });

  group('steps', () {
    testWidgets('amount first: no category, no Save until Next',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (_) async => true));
      expect(find.text('Food'), findsNothing);
      expect(find.text('Save Expense'), findsNothing);
      expect(find.byType(AmountKeypad), findsOneWidget);

      await _keys(tester, '7');
      await _next(tester);
      expect(find.text('Food'), findsOneWidget);
      expect(find.text('Save Expense'), findsOneWidget);
      // The keypad belongs to the amount step only.
      expect(find.byType(AmountKeypad), findsNothing);
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'date and details pills split the row evenly and never truncate '
          'at ${scale}x', (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(_host(
            scale: scale,
            wallets: const [
              WalletOption(id: 'main', name: 'Main'),
              WalletOption(id: 'cash', name: 'Cash'),
            ],
            initialWalletId: 'main',
            onSubmit: (_) async => true));
        Rect pill(String label) => tester.getRect(find
            .ancestor(of: find.text(label), matching: find.byType(Container))
            .first);
        final date = pill('Today'), details = pill('Details');
        expect(date.width, closeTo(details.width, 1));
        expect(date.height, closeTo(details.height, 1));
        // Together they span the row (360 less the 10px gap).
        expect(date.width + details.width, greaterThan(345));
        for (final label in ['Today', 'Details']) {
          final p = tester.renderObject<RenderParagraph>(find.text(label));
          expect(p.didExceedMaxLines, isFalse, reason: label);
        }
        expect(tester.takeException(), isNull);
        // The wallet is chosen on step 2, next to the category.
        expect(find.text('Main'), findsNothing);
      });
    }

    testWidgets('the summary chip leads back to the amount', (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (_) async => true));
      await _keys(tester, '5');
      await _next(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('^Change amount')).first);
      await tester.pumpAndSettle();
      expect(find.text('Next'), findsOneWidget);
    });

    testWidgets('After this follows the figure and says when it is over',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(
          monthBudget: (limit: 1000, spent: 400), onSubmit: (_) async => true));
      expect(find.textContaining('600 left'), findsOneWidget);
      expect(find.textContaining('After this'), findsNothing);

      await _keys(tester, '250');
      expect(find.textContaining(RegExp('After this: .*350 left')),
          findsOneWidget);
      expect(find.byType(MoonDisc), findsOneWidget);

      await _keys(tester, '0');
      expect(find.textContaining(RegExp('over budget by .*1,900')),
          findsOneWidget);
      expect(find.byType(MoonDisc), findsNothing, reason: 'icon + words');
    });

    testWidgets('no budget line without a budget or for another month',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (_) async => true));
      expect(find.textContaining(' left'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      final old = DateTime.now().subtract(const Duration(days: 70));
      await tester.pumpWidget(_host(
          monthBudget: (limit: 1000, spent: 400),
          draft: TransactionModel(
              id: '',
              userId: 'u',
              title: 'Old',
              amount: 5,
              type: 'expense',
              category: 'Food',
              date: old),
          onSubmit: (_) async => true));
      expect(find.textContaining(' left'), findsNothing);
    });

    testWidgets('step 2 is the category only', (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (_) async => true));
      expect(find.text('Today'), findsOneWidget);
      expect(find.byKey(const ValueKey('details-button')), findsOneWidget);
      await _keys(tester, '5');
      await _next(tester);
      expect(find.text('Today'), findsNothing);
      expect(find.byKey(const ValueKey('details-button')), findsNothing);
      expect(find.text('Food'), findsOneWidget);
    });

    testWidgets('back on the category step returns to the amount, kept',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (_) async => true));
      await _keys(tester, '42');
      await _next(tester);
      await Navigator.of(tester.element(find.byType(TransactionForm)))
          .maybePop();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.text('Next'), findsOneWidget);
      expect(find.text('42'), findsOneWidget);
    });

    testWidgets('a known note preselects its category', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        guessCategory: (type, title) => title == 'Uber' ? 'Bills' : null,
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      await _title(tester, 'Uber');
      await _keys(tester, '5');
      await _next(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.category, 'Bills');
    });

    testWidgets('a picked category is not overridden by the guess',
        (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        guessCategory: (type, title) => 'Bills',
        onSubmit: (r) async {
          got = r;
          return true;
        },
      ));
      await _title(tester, 'Uber');
      await _keys(tester, '5');
      await _next(tester);
      await tester.tap(find.text('Food'));
      await _back(tester);
      await _next(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.category, 'Food');
    });
  });

  group('shops', () {
    testWidgets('a shop tap fills the title and picks its category',
        (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(onSubmit: (r) async {
        got = r;
        return true;
      }));
      await _keys(tester, '5');
      await _next(tester);
      await tester.tap(find.text('Dialog'));
      await tester.pump();
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.title, 'Dialog');
      expect(got!.category, 'Bills');
    });

    testWidgets('the Shops row is for expenses only', (tester) async {
      await _tall(tester);
      await tester.pumpWidget(
          _host(allowTypeSwitch: true, onSubmit: (_) async => true));
      await _keys(tester, '5');
      await _next(tester);
      expect(find.text('Shops'), findsOneWidget);
      await _back(tester);
      await tester.tap(find.text('Income'));
      await tester.pumpAndSettle();
      await _next(tester);
      expect(find.text('Shops'), findsNothing);
    });

    testWidgets('a shop keeps a typed note and only picks the category',
        (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(onSubmit: (r) async {
        got = r;
        return true;
      }));
      await _title(tester, 'Phone top-up for Amma');
      await _keys(tester, '5');
      await _next(tester);
      await tester.tap(find.text('Dialog'));
      await tester.pump();
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.title, 'Phone top-up for Amma');
      expect(got!.category, 'Bills');
    });

    testWidgets('tapping the picked shop again clears it', (tester) async {
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(onSubmit: (r) async {
        got = r;
        return true;
      }));
      await _keys(tester, '5');
      await _next(tester);
      // The summary chip shows the title too, so tap the tile by its label.
      await tester.tap(find.bySemanticsLabel('Dialog, shop'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Dialog, shop'));
      await tester.pump();
      expect(
          tester
              .getSemantics(find.bySemanticsLabel('Dialog, shop'))
              .flagsCollection
              .isSelected,
          isNot(Tristate.isTrue));
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.title, isNot('Dialog'));
    });

    testWidgets('a note that only mentions a shop does not select it',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (_) async => true));
      await _title(tester, 'Lunch at KFC');
      await _keys(tester, '5');
      await _next(tester);
      expect(
          tester
              .getSemantics(find.bySemanticsLabel('KFC, shop'))
              .flagsCollection
              .isSelected,
          isNot(Tristate.isTrue));
    });
  });

  group('foreign charge', () {
    testWidgets('shows the charge and its rate, and a new rate converts again',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      await _tall(tester);
      TransactionFormResult? got;
      await tester.pumpWidget(_host(
        onSubmit: (r) async {
          got = r;
          return true;
        },
        draft: TransactionModel(
            id: '',
            userId: 'local',
            title: 'OPENAI *CHATGPT SUBSCR',
            amount: 1500,
            type: 'expense',
            category: '',
            date: DateTime(2026, 12, 10, 15),
            notes: 'Charged USD 5.00'),
        foreign: const ForeignCharge(
            currency: 'USD', amount: 5, home: 'LKR', rate: 300),
      ));
      expect(find.text('1,500'), findsOneWidget);
      expect(find.text('USD 5.00 at 300'), findsOneWidget);

      await tester.tap(find.text('Change rate'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '310.5');
      await tester.pump();
      await tester.tap(find.text('Use this rate'));
      await tester.pumpAndSettle();

      expect(find.text('USD 5.00 at 310.5'), findsOneWidget);
      expect(await FxRates.load('USD', 'LKR'), 310.5);
      await _next(tester);
      await tester.tap(find.text('Save Expense'));
      await tester.pump();
      expect(got!.amount, 1552.5);
      expect(got!.title, 'OPENAI *CHATGPT SUBSCR');
    });

    testWidgets('a new rate keeps an amount the user typed', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await _tall(tester);
      await tester.pumpWidget(_host(
        onSubmit: (_) async => true,
        draft: TransactionModel(
            id: '',
            userId: 'local',
            title: 'OPENAI',
            amount: 1500,
            type: 'expense',
            category: '',
            date: DateTime(2026, 12, 10),
            notes: ''),
        foreign: const ForeignCharge(
            currency: 'USD', amount: 5, home: 'LKR', rate: 300),
      ));
      await tester.tap(find.byIcon(Symbols.backspace_rounded));
      await tester.pump();
      expect(find.text('150'), findsOneWidget);
      await tester.tap(find.text('Change rate'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '310');
      await tester.pump();
      await tester.tap(find.text('Use this rate'));
      await tester.pumpAndSettle();
      expect(find.text('USD 5.00 at 310'), findsOneWidget);
      expect(find.text('150'), findsOneWidget);
    });
  });

  group('feel', () {
    const two = [
      WalletOption(id: 'main', name: 'Main'),
      WalletOption(id: 'cash', name: 'Cash'),
    ];

    /// How much the carried amount is scaled right now (1 when at rest).
    double carriedScale(WidgetTester tester) => tester
        .widget<Transform>(find
            .descendant(
                of: find.byType(CarryFrom), matching: find.byType(Transform))
            .first)
        .transform
        .storage[0];

    testWidgets('the amount is carried into the summary pill and back',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (_) async => true));
      await _keys(tester, '1250');
      await tester.tap(find.text('Next'));
      await tester.pump(); // step 2, measuring
      await tester.pump(); // the flight starts at the figure's size
      await tester.pump(const Duration(milliseconds: 16));
      expect(carriedScale(tester), greaterThan(1));
      await tester.pumpAndSettle();
      expect(carriedScale(tester), 1);

      await tester.tap(find.bySemanticsLabel(RegExp('^Change amount')).first);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(carriedScale(tester), lessThan(1));
      await tester.pumpAndSettle();
      expect(carriedScale(tester), 1);
      expect(find.text('Next'), findsOneWidget);
    });

    testWidgets('under reduced motion the amount does not travel',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _host(onSubmit: (_) async => true)));
      await _keys(tester, '1250');
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump();
      expect(carriedScale(tester), 1);
    });

    testWidgets('a wallet pill presses in and ticks when it changes',
        (tester) async {
      await _tall(tester);
      final haptics = <String?>[];
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments as String?);
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.pumpWidget(_host(
          wallets: two, initialWalletId: 'main', onSubmit: (_) async => true));
      await _keys(tester, '5');
      await _next(tester);
      haptics.clear();
      double scale() => tester
          .widget<AnimatedScale>(find
              .ancestor(
                  of: find.text('Cash'), matching: find.byType(AnimatedScale))
              .first)
          .scale;
      final g = await tester.startGesture(tester.getCenter(find.text('Cash')));
      await tester.pump();
      expect(scale(), 0.96);
      await g.up();
      await tester.pumpAndSettle();
      expect(scale(), 1);
      expect(haptics, ['HapticFeedbackType.selectionClick']);
      // Picking the wallet already chosen says nothing.
      await tester.tap(find.text('Cash'));
      await tester.pumpAndSettle();
      expect(haptics, hasLength(1));
    });

    double chevronTurns(WidgetTester tester, Finder pill) => tester
        .widget<AnimatedRotation>(
            find.descendant(of: pill, matching: find.byType(AnimatedRotation)))
        .turns;
    Finder datePill(String label) => find.ancestor(
        of: find.text(label), matching: find.byType(PopupMenuButton<int>));
    final details = find.byKey(const ValueKey('details-button'));

    testWidgets('the date pill presses in and its chevron turns up while open',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (_) async => true));
      expect(chevronTurns(tester, datePill('Today')), 0);
      final g = await tester.startGesture(tester.getCenter(find.text('Today')));
      await tester.pump();
      expect(
          tester
              .widget<AnimatedScale>(find
                  .ancestor(
                      of: find.text('Today'),
                      matching: find.byType(AnimatedScale))
                  .first)
              .scale,
          0.97);
      await g.up();
      await tester.pumpAndSettle();
      expect(chevronTurns(tester, datePill('Today')), 0.5);
      await tester.tap(find.text('Yesterday').last);
      await tester.pumpAndSettle();
      expect(chevronTurns(tester, datePill('Yesterday')), 0);
    });

    testWidgets('the Details chevron turns up while its sheet is open',
        (tester) async {
      await _tall(tester);
      await tester.pumpWidget(_host(onSubmit: (_) async => true));
      await _openDetails(tester);
      expect(chevronTurns(tester, details), 0.5);
      await _done(tester);
      expect(chevronTurns(tester, details), 0);
    });

    group('keyboard', () {
      setUp(() => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional);
      tearDown(() => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic);

      testWidgets('focus follows the step: summary pill, then the amount',
          (tester) async {
        await _tall(tester);
        await tester.pumpWidget(_host(onSubmit: (_) async => true));
        await _keys(tester, '5');
        await _next(tester);
        final onPill = FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<Tappable>()
            ?.label;
        expect(onPill, startsWith('Change amount'));
        await _back(tester);
        expect(
            FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<AmountInput>(),
            isNotNull);
      });

      testWidgets('the date pill shows a ring while focused', (tester) async {
        await _tall(tester);
        await tester.pumpWidget(_host(onSubmit: (_) async => true));
        Decoration? ring() => tester
            .widget<Container>(find
                .ancestor(
                    of: find.text('Today'), matching: find.byType(Container))
                .first)
            .foregroundDecoration;
        expect(ring(), isNull);
        Focus.of(tester.element(find.text('Today'))).requestFocus();
        await tester.pump();
        expect(ring(), isNotNull);
      });
    });
  });
}
