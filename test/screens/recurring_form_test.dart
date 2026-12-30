import 'package:expense_tracker/models/recurring_transaction_model.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/recurring_transactions_screen.dart';
import 'package:expense_tracker/services/recurring_transaction_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/app_button.dart';
import 'package:expense_tracker/widgets/inputs/filter_chip_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

class _Fake extends RecurringTransactionService {
  _Fake(this.items);
  final List<RecurringTransactionModel> items;
  final List<RecurringTransactionModel> added = [];
  RecurringTransactionModel? updated;
  @override
  Future<List<RecurringTransactionModel>> getAll(String userId) async => items;
  @override
  Future<RecurringTransactionModel> add(RecurringTransactionModel model) async {
    added.add(model);
    return model;
  }

  @override
  Future<void> update(RecurringTransactionModel model) async => updated = model;
}

final _rent = RecurringTransactionModel(
  id: 'rent',
  userId: 'u1',
  title: 'Rent',
  amount: 300,
  type: 'expense',
  category: 'Food',
  frequency: 'monthly',
  nextDueDate: DateTime.now().add(const Duration(days: 10)),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<_Fake> pump(WidgetTester tester,
      {RecurringTransactionModel? item,
      Size size = const Size(390, 844),
      double textScale = 1}) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // Never the empty page: its artwork animates for ever.
    final fake = _Fake([item ?? _rent]);
    final provider = RecurringTransactionProvider(service: fake);
    await provider.fetchAndProcess('u1');
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider.value(value: provider),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const RecurringTransactionsScreen(),
        builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: child!),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    return fake;
  }

  Future<void> openAdd(WidgetTester tester) async {
    await tester.tap(find.byIcon(Symbols.add_rounded).last);
    await tester.pumpAndSettle();
    expect(find.text('Add recurring'), findsOneWidget);
  }

  final save = find.widgetWithText(AppButton, 'Save');

  testWidgets('a new payment never ends unless a duration is picked',
      (tester) async {
    final fake = await pump(tester);
    await openAdd(tester);

    final chips = tester.widgetList<AppFilterChip>(find.byType(AppFilterChip));
    expect(chips.first.label, 'No end');
    expect(chips.first.selected, isTrue);
    expect(find.textContaining('no end date'), findsOneWidget);
    // Chips sit side by side, each as wide as its words.
    double top(String label) =>
        tester.getTopLeft(find.widgetWithText(AppFilterChip, label)).dy;
    expect(top('3 months'), top('No end'));

    await tester.enterText(find.byType(TextField).at(0), 'Netflix');
    await tester.enterText(find.byType(TextField).at(1), '1500');
    // Save is on screen without scrolling.
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(fake.added.single.title, 'Netflix');
    expect(fake.added.single.endDate, isNull);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets(
      '3 months saves an end that books three payments, as the words say',
      (tester) async {
    final fake = await pump(tester);
    await openAdd(tester);
    await tester.tap(find.text('3 months'));
    await tester.enterText(find.byType(TextField).at(0), 'Course');
    await tester.enterText(find.byType(TextField).at(1), '1500');
    await tester.pumpAndSettle();

    await tester.tap(save);
    await tester.pumpAndSettle();
    final saved = fake.added.single;
    final dates = saved.dueDatesUntil(DateTime(2100));
    expect(dates, hasLength(3));
    // The end is that third payment's own day.
    expect(DateUtils.dateOnly(dates.last), saved.endDate);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Next due is above Duration and in view without scrolling',
      (tester) async {
    await pump(tester);
    await openAdd(tester);

    final due = find.text('NEXT DUE');
    expect(tester.getTopLeft(due).dy,
        lessThan(tester.getTopLeft(find.text('DURATION')).dy));
    expect(find.byIcon(Symbols.calendar_today_rounded).hitTestable(),
        findsOneWidget);
  });

  testWidgets('the words follow the frequency and the duration',
      (tester) async {
    await pump(tester, size: const Size(390, 1200));
    await openAdd(tester);

    await tester.tap(find.text('Weekly'));
    await tester.tap(find.text('3 months'));
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp('^Every week from .* until ')),
        findsOneWidget);

    // Custom with no number yet must not read as "no end date".
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    expect(find.textContaining('no end date'), findsNothing);
    expect(find.text('Enter the number of months'), findsOneWidget);
    // A number no calendar can hold is refused, not worked out.
    await tester.enterText(find.byType(TextField).last, '999999999');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Enter the number of months'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '9');
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp('^Every week from .* until ')),
        findsOneWidget);
  });

  testWidgets('Save stays whole on small screens and at 2x text',
      (tester) async {
    for (final (size, scale) in const [
      (Size(360, 640), 1.0),
      (Size(360, 640), 2.0),
      (Size(780, 360), 2.0),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, size: size, textScale: scale);
      await openAdd(tester);
      expect(tester.takeException(), isNull);
      expect(save.hitTestable(), findsOneWidget);
      expect(tester.getRect(save).bottom, lessThanOrEqualTo(size.height));
    }
  });

  testWidgets('the sheet fits with the keyboard up, also in landscape',
      (tester) async {
    addTearDown(tester.view.reset);
    for (final (size, keyboard, scale) in const [
      (Size(360, 640), 280.0, 1.0),
      (Size(360, 640), 280.0, 2.0),
      (Size(780, 360), 200.0, 1.0),
      (Size(780, 360), 200.0, 2.0),
    ]) {
      await tester.pumpWidget(const SizedBox());
      tester.view.viewInsets = FakeViewPadding.zero;
      await pump(tester, size: size, textScale: scale);
      await openAdd(tester);
      tester.view.viewInsets =
          FakeViewPadding(bottom: keyboard * tester.view.devicePixelRatio);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$size at $scale');
    }
  });

  testWidgets('a payment in its last month keeps its end date on edit',
      (tester) async {
    final due = DateTime.now().add(const Duration(days: 1));
    final end = DateTime(due.year, due.month, due.day);
    final fake = await pump(tester,
        item: RecurringTransactionModel(
          id: 'gym',
          userId: 'u1',
          title: 'Gym',
          amount: 50,
          type: 'expense',
          category: 'Food',
          frequency: 'monthly',
          nextDueDate: due,
          endDate: end,
        ));
    await tester.tap(find.text('Gym').last);
    await tester.pumpAndSettle();
    // Tapping the choice that is already on changes nothing.
    await tester.ensureVisible(find.text('Custom'));
    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Gym (new)');
    await tester.ensureVisible(find.text('Update'));
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(fake.updated?.title, 'Gym (new)');
    expect(fake.updated?.endDate, end);
    await tester.pump(const Duration(seconds: 5));
  });
}
