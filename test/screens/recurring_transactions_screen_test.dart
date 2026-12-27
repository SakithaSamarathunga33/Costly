import 'package:expense_tracker/widgets/inputs/app_switch.dart';
import 'package:expense_tracker/models/recurring_transaction_model.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/recurring_transactions_screen.dart';
import 'package:expense_tracker/services/recurring_transaction_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeRecurring extends RecurringTransactionService {
  _FakeRecurring(this.items);
  final List<RecurringTransactionModel> items;
  @override
  Future<List<RecurringTransactionModel>> getAll(String userId) async => items;
}

RecurringTransactionModel _template(String title, double amount, String type,
        {bool active = true}) =>
    RecurringTransactionModel(
      id: title,
      userId: 'u1',
      title: title,
      amount: amount,
      type: type,
      category: type == 'income' ? 'Salary' : 'Food',
      frequency: 'monthly',
      // Not due yet, so fetchAndProcess books nothing.
      nextDueDate: DateTime.now().add(const Duration(days: 10)),
      isActive: active,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pump(WidgetTester tester,
      {Size size = const Size(390, 1200), double textScale = 1}) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final recurring = RecurringTransactionProvider(
      service: _FakeRecurring([
        _template('Pay', 1000, 'income'),
        _template('Rent', 300, 'expense'),
        _template('Gym', 50, 'expense', active: false),
      ]),
    );
    await recurring.fetchAndProcess('u1');
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider.value(value: recurring),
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
  }

  testWidgets('the header nets the active templates per month', (tester) async {
    await pump(tester);

    // + 1000 − 300; the paused Gym does not count.
    expect(find.text('+ \$ 700'), findsOneWidget);
    expect(find.text('each month · \$ 1,000 in, \$ 300 out'), findsOneWidget);
    expect(find.byType(AppSwitch), findsNWidgets(3));
    expect(find.text('Next up'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);

    await tester.tap(find.text('Expenses').last);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(AppSwitch), findsNWidgets(2));

    // A row still opens the editor.
    await tester.tap(find.text('Rent').last);
    await tester.pumpAndSettle();
    expect(find.text('Edit recurring'), findsOneWidget);
  });

  testWidgets('rows fit a 360px phone at 2x text', (tester) async {
    await pump(tester, size: const Size(360, 780), textScale: 2);
    expect(tester.takeException(), isNull);
    expect(find.text('Next up'), findsOneWidget);
  });

  testWidgets('a small phone at 2x text and landscape keep room for the list',
      (tester) async {
    for (final size in const [Size(360, 640), Size(780, 360)]) {
      await pump(tester, size: size, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(ListView)).height,
          greaterThan(size.height * 0.4));
    }
  });
}
