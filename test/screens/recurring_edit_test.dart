import 'package:expense_tracker/models/recurring_transaction_model.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/recurring_transactions_screen.dart';
import 'package:expense_tracker/services/recurring_transaction_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/app_switch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Fake extends RecurringTransactionService {
  _Fake(this.items);
  final List<RecurringTransactionModel> items;
  RecurringTransactionModel? saved;
  @override
  Future<List<RecurringTransactionModel>> getAll(String userId) async => items;
  @override
  Future<void> update(RecurringTransactionModel model) async => saved = model;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The 31st template that clamped to the 28th last month, with a fixed end.
  final end = DateTime(2031, 6, 30);
  final template = RecurringTransactionModel(
    id: 'rent',
    userId: 'u1',
    title: 'Rent',
    amount: 300,
    type: 'expense',
    category: 'Food',
    frequency: 'monthly',
    nextDueDate: DateTime.now().add(const Duration(days: 10)),
    endDate: end,
    anchorDay: 31,
  );

  Future<_Fake> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final fake = _Fake([template]);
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
          theme: AppTheme.dark, home: const RecurringTransactionsScreen()),
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Rent').last);
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('editing only the title keeps the anchor day and end date',
      (tester) async {
    final fake = await open(tester);

    await tester.enterText(find.byType(TextField).first, 'Rent (flat)');
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(fake.saved!.title, 'Rent (flat)');
    expect(fake.saved!.anchorDay, 31);
    expect(fake.saved!.endDate, end);
    expect(fake.saved!.nextDueDate, template.nextDueDate);
  });

  testWidgets('tapping into the months field without typing keeps the end date',
      (tester) async {
    final fake = await open(tester);
    // The end is years away, so the form shows it as a custom month count.
    final due = template.nextDueDate;
    final count = (end.year - due.year) * 12 + (end.month - due.month);
    final months = find.byWidgetPredicate(
        (w) => w is EditableText && w.controller.text == '$count');
    await tester.ensureVisible(months);
    await tester.tap(months);
    await tester.pump();
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(fake.saved!.endDate, end);
  });

  testWidgets('choosing a duration sets a new end date', (tester) async {
    final fake = await open(tester);

    await tester.ensureVisible(find.text('No end'));
    await tester.tap(find.text('No end'));
    await tester.pump();
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(fake.saved!.endDate, isNull);
    expect(fake.saved!.anchorDay, 31);
  });

  testWidgets('rows name their switch and menu', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final provider = RecurringTransactionProvider(service: _Fake([template]));
    await provider.fetchAndProcess('u1');
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider.value(value: provider),
      ],
      child: MaterialApp(
          theme: AppTheme.dark, home: const RecurringTransactionsScreen()),
    ));
    await tester.pump(const Duration(seconds: 1));

    expect(find.byTooltip('More options for Rent'), findsOneWidget);
    expect(tester.getSemantics(find.byType(AppSwitch)).label, 'Active, Rent');
    handle.dispose();
  });
}
