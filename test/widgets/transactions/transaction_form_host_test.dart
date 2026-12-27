import 'package:expense_tracker/widgets/feedback/tappable.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/services/wallet_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/transactions/transaction_form.dart';
import 'package:expense_tracker/widgets/transactions/transaction_form_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeWallets extends WalletService {
  final stored = <WalletModel>[];
  var _next = 0;
  @override
  Future<List<WalletModel>> getAll(String userId) async => List.of(stored);
  @override
  Future<WalletModel> add(WalletModel wallet) async {
    final w = wallet.copyWith(id: 'w${_next++}');
    stored.add(w);
    return w;
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  late WalletProvider wallets;

  setUp(() async {
    wallets = WalletProvider(service: _FakeWallets());
    await wallets.fetch('u1');
    await wallets.add(
        userId: 'u1',
        name: 'Cash',
        icon: 'payments',
        color: 1,
        openingBalance: 0);
    // The user last saved something from Cash.
    SharedPreferences.setMockInitialValues(
        {'last_wallet_id': wallets.wallets.last.id});
  });

  Widget app(Widget host) => MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ProfileProvider()),
          ChangeNotifierProvider(create: (_) => CategoryProvider()),
          ChangeNotifierProvider(create: (_) => BudgetProvider()),
          ChangeNotifierProvider(create: (_) => TransactionProvider()),
          ChangeNotifierProvider.value(value: wallets),
        ],
        child: MaterialApp(theme: AppTheme.dark, home: Scaffold(body: host)),
      );

  testWidgets(
      'editing an old row without a wallet keeps it on the default, not the last used',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    TransactionFormResult? got;
    await tester.pumpWidget(app(TransactionFormHost(
      initialType: 'expense',
      submitLabel: 'Save changes',
      initial: TransactionModel(
          id: 't',
          userId: 'u1',
          title: 'Old',
          amount: 10,
          type: 'expense',
          category: 'Food',
          date: DateTime(2026, 9, 1)),
      onSubmit: (_, r) async {
        got = r;
        return true;
      },
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(_picked(tester, 'Main'), isTrue);
    expect(_picked(tester, 'Cash'), isFalse);
    await tester.tap(find.text('Save changes'));
    await tester.pump();
    expect(got!.walletId, wallets.defaultWallet.id);
  });

  testWidgets('a new sheet starts on the last-used wallet and is not dirty',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(app(TransactionFormHost(
      initialType: 'expense',
      submitLabel: 'Save expense',
      onSubmit: (_, __) async => true,
    )));
    await tester.pumpAndSettle();

    // Nothing was typed, so back must not ask to discard.
    final popped =
        await Navigator.of(tester.element(find.byType(TransactionForm)))
            .maybePop();
    await tester.pumpAndSettle();
    expect(popped, isFalse); // a `home:` route cannot pop, and no dialog
    expect(find.text('Discard changes?'), findsNothing);

    // The wallet pill sits on step 2, beside the category.
    await tester.tap(find.descendant(
        of: find.byType(AmountKeypad), matching: find.text('5')));
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(_picked(tester, 'Cash'), isTrue);
  });
}

/// Whether the wallet pill [name] is the chosen one.
bool _picked(WidgetTester tester, String name) =>
    tester
        .widget<Tappable>(find
            .ancestor(of: find.text(name), matching: find.byType(Tappable))
            .first)
        .selected ??
    false;
