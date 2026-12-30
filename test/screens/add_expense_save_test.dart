import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/add_expense.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/transactions/transaction_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoDbProfile extends ProfileProvider {
  @override
  Future<void> initialize() async {}
}

/// Saves without a database.
class _SavingTx extends TransactionProvider {
  @override
  Future<bool> addExpense({
    required String userId,
    required String title,
    required double amount,
    required String category,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
    String? walletId,
  }) async =>
      true;
}

/// Two wallets, so the confirmation names the one used.
class _TwoWallets extends WalletProvider {
  static final _list = [
    WalletModel(
        id: 'main',
        userId: 'local',
        name: 'Main',
        isDefault: true,
        createdAt: DateTime(2026)),
    WalletModel(
        id: 'card', userId: 'local', name: 'Card', createdAt: DateTime(2026)),
  ];
  @override
  List<WalletModel> get wallets => _list;
  @override
  bool get hasMany => true;
  @override
  WalletModel get defaultWallet => _list.first;
  @override
  WalletModel? byId(String? id) =>
      id == null ? _list.first : _list.where((w) => w.id == id).firstOrNull;
}

/// Home with an Open button that pushes the add sheet the way the app's
/// `_sheetRoute` does (non-opaque) and keeps what it returns.
Widget _app(ValueChanged<Object?> onResult, {WalletProvider? wallets}) =>
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ProfileProvider>(create: (_) => _NoDbProfile()),
        ChangeNotifierProvider<TransactionProvider>(create: (_) => _SavingTx()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ChangeNotifierProvider<WalletProvider>(
            create: (_) => wallets ?? WalletProvider()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async => onResult(
                    await Navigator.of(context).push<Object?>(PageRouteBuilder(
                  opaque: false,
                  pageBuilder: (_, __, ___) => const AddExpenseScreen(),
                ))),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
      'Save hands the result back once the card is done, and back waits',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Object? result = 'not yet';
    await tester.pumpWidget(_app((r) => result = r));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(
        of: find.byType(AmountKeypad), matching: find.text('5')));
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save expense'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Expense added'), findsOneWidget);
    // Signed and in red, with what it was for and when; one wallet, unnamed.
    expect(find.text('− \$ 5'), findsWidgets);
    expect(find.text('Food · Today'), findsOneWidget);

    // System back while the card is up neither closes it nor loses the save.
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Expense added'), findsOneWidget);
    expect(result, 'not yet');

    await tester.pump(const Duration(seconds: 1));
    expect(result, isA<TransactionFormResult>());
    expect((result! as TransactionFormResult).amount, 5);
    // The pill's place on screen, for the amount to be carried from.
    expect((result! as TransactionFormResult).amountRect, isNotNull);
    await tester.pumpAndSettle();
    expect(find.text('Expense added'), findsNothing);
    expect(find.text('Save expense'), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('with several wallets the confirmation names the one used',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app((_) {}, wallets: _TwoWallets()));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(AmountKeypad), matching: find.text('5')));
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save expense'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('Food · Today · Main'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });
}
