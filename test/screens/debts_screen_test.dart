import 'package:expense_tracker/models/debt_model.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/debt_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/screens/debts_screen.dart';
import 'package:expense_tracker/services/debt_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/app_switch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeDebts extends DebtService {
  _FakeDebts(this.stored);
  final List<DebtModel> stored;
  @override
  Future<List<DebtModel>> getAll(String userId) async => List.of(stored);
}

DebtModel _debt(String id, String type, double total,
        {double paid = 0, DateTime? due, int installments = 0}) =>
    DebtModel(
      id: id,
      userId: 'u1',
      name: 'Loan $id',
      person: installments > 0 ? 'Koko' : 'Sam',
      totalAmount: total,
      paidAmount: paid,
      debtType: type,
      dueDate: due,
      installments: installments,
      purchaseDate: installments > 0 ? DateTime.now() : null,
      createdAt: DateTime(2026, 1, 1),
    );

Future<void> _pump(WidgetTester tester, DebtProvider debts,
    {Size size = const Size(390, 1200), double textScale = 1}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => ProfileProvider()),
      ChangeNotifierProvider(create: (_) => TransactionProvider()),
      ChangeNotifierProvider(create: (_) => CategoryProvider()),
      ChangeNotifierProvider.value(value: debts),
    ],
    child: MaterialApp(
      theme: AppTheme.dark,
      home: const DebtsScreen(),
      builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale, maxScaleFactor: textScale, child: child!),
    ),
  ));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the Aurora header shows what is still to pay, never a sum',
      (tester) async {
    final debts = DebtProvider(
      service: _FakeDebts([
        _debt('a', 'owed_by_me', 500,
            paid: 200, due: DateTime.now().subtract(const Duration(days: 3))),
        _debt('b', 'owed_by_me', 100),
        _debt('c', 'owed_to_me', 250),
      ]),
    );
    await debts.fetchDebts('u1');
    await _pump(tester, debts);

    // 300 + 100 owed by me, 250 owed to me: only the 400 is "to pay".
    expect(find.text('\$ 400'), findsOneWidget);
    expect(find.text('still to pay'), findsOneWidget);
    expect(find.textContaining('650'), findsNothing);
    expect(find.text('I owe'), findsOneWidget);
    expect(find.text('Owed to you: \$ 250'), findsOneWidget);
    // Both of my debts are rows, each with a word under its amount.
    expect(find.text('Loan a'), findsOneWidget);
    expect(find.text('Loan b'), findsOneWidget);
    expect(find.text('left'), findsNWidgets(2));
    expect(find.textContaining('Overdue since'), findsOneWidget);
    expect(find.text('Record payment'), findsNWidgets(2));

    // The grouped rows keep the payment flow.
    await tester.tap(find.text('Record payment').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Pay remaining'), findsOneWidget);
  });

  testWidgets('Owed to me leads with what is owed to the user', (tester) async {
    final debts = DebtProvider(
      service: _FakeDebts([
        _debt('a', 'owed_by_me', 100),
        _debt('c', 'owed_to_me', 250),
      ]),
    );
    await debts.fetchDebts('u1');
    await _pump(tester, debts);
    await tester.tap(find.text('Owed to me'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('\$ 250'), findsWidgets);
    expect(find.text('still owed to you'), findsOneWidget);
    expect(find.text('You owe: \$ 100'), findsOneWidget);
  });

  testWidgets('rows fit a 360px phone at 2x text', (tester) async {
    final debts = DebtProvider(
      service: _FakeDebts([
        _debt('a', 'owed_by_me', 500,
            paid: 200, due: DateTime.now().add(const Duration(days: 2))),
        _debt('b', 'owed_by_me', 100),
      ]),
    );
    await debts.fetchDebts('u1');
    await _pump(tester, debts, size: const Size(360, 780), textScale: 2);
    expect(tester.takeException(), isNull);
    expect(find.text('Loan a'), findsOneWidget);
  });

  testWidgets('Pay later keeps its own segment and Mark paid', (tester) async {
    final debts = DebtProvider(
      service: _FakeDebts([
        _debt('a', 'owed_by_me', 100),
        _debt('p', 'owed_by_me', 3000, installments: 3),
      ]),
    );
    await debts.fetchDebts('u1');
    await _pump(tester, debts);

    expect(find.text('Loan p'), findsNothing);
    await tester.tap(find.text('Pay later'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Loan p'), findsOneWidget);
    expect(find.text('Loan a'), findsNothing);
    expect(find.text('Mark paid'), findsOneWidget);
  });

  testWidgets('each row names itself to assistive tech', (tester) async {
    final handle = tester.ensureSemantics();
    final debts = DebtProvider(
      service: _FakeDebts([_debt('a', 'owed_by_me', 500)]),
    );
    await debts.fetchDebts('u1');
    await _pump(tester, debts);

    expect(find.byTooltip('More options for Loan a'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Record payment.*Loan a')),
        findsOneWidget);
    handle.dispose();
  });

  testWidgets('a payment amount keeps at most two decimals', (tester) async {
    final debts = DebtProvider(
      service: _FakeDebts([_debt('a', 'owed_by_me', 500)]),
    );
    await debts.fetchDebts('u1');
    await _pump(tester, debts);
    await tester.tap(find.text('Record payment'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '12.3456');
    await tester.pump();

    expect(find.text('12.34'), findsOneWidget);
  });

  testWidgets('Pay remaining fills a cents-clean amount', (tester) async {
    final debts = DebtProvider(
      service: _FakeDebts([_debt('a', 'owed_by_me', 890.68, paid: 218.31)]),
    );
    await debts.fetchDebts('u1');
    await _pump(tester, debts);
    await tester.tap(find.text('Record payment'));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Pay remaining'));
    await tester.pump();

    expect(find.text('672.37'), findsOneWidget);
  });

  testWidgets('the checkout switch is named', (tester) async {
    final handle = tester.ensureSemantics();
    final debts = DebtProvider(service: _FakeDebts([]));
    await debts.fetchDebts('u1');
    await _pump(tester, debts);
    await tester.tap(find.text('Pay later'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Add plan'));
    await tester.pump(const Duration(seconds: 1));

    final toggle = find.byType(AppSwitch);
    await tester.ensureVisible(toggle);
    expect(tester.getSemantics(toggle).label,
        contains('First installment paid at checkout'));
    handle.dispose();
  });
}
