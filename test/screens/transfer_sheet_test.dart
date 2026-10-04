import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/providers/auth_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/transfer_sheet.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/services/wallet_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeTx extends TransactionService {
  var _next = 0;
  @override
  Future<TransactionModel> addTransaction({
    required String userId,
    required String title,
    required double amount,
    required String type,
    required String category,
    required DateTime date,
    String notes = '',
    List<String> tags = const [],
    String? receiptUrl,
    String? splitId,
    String? walletId,
    String? toWalletId,
  }) async =>
      TransactionModel(
        id: 't${_next++}',
        userId: userId,
        title: title,
        amount: amount,
        type: type,
        category: category,
        date: date,
        notes: notes,
        walletId: walletId,
        toWalletId: toWalletId,
      );

  @override
  Future<void> updateTransaction(TransactionModel transaction) async {}
}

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

Future<(TransactionProvider, WalletProvider)> _providers(
    {int wallets = 2}) async {
  final tx = TransactionProvider(service: _FakeTx());
  final w = WalletProvider(service: _FakeWallets());
  await w.fetch('u1'); // creates Main
  if (wallets > 1) {
    await w.add(
        userId: 'u1',
        name: 'Cash',
        icon: 'payments',
        color: 1,
        openingBalance: 0);
  }
  return (tx, w);
}

Widget _app(TransactionProvider tx, WalletProvider w, Widget home) =>
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider.value(value: tx),
        ChangeNotifierProvider.value(value: w),
      ],
      child: MaterialApp(theme: AppTheme.dark, home: home),
    );

Future<void> _keys(WidgetTester tester, String value) async {
  for (final k in value.split('')) {
    await tester.tap(
        find.descendant(of: find.byType(AmountKeypad), matching: find.text(k)));
  }
  await tester.pump();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  testWidgets('starts from the default wallet into the other one and saves',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final (tx, w) = await _providers();

    await tester.pumpWidget(_app(tx, w, const TransferSheet()));
    await tester.pumpAndSettle();
    expect(find.text('Main'), findsOneWidget);
    expect(find.text('Cash'), findsOneWidget);

    await _keys(tester, '200');
    await tester.tap(find.text('Move money'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    final row = tx.transfers.single;
    expect(row.amount, 200);
    expect(row.walletId, w.defaultWallet.id);
    expect(row.toWalletId, w.wallets.last.id);
  });

  testWidgets('refuses a transfer into the same wallet', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final (tx, w) = await _providers();

    await tester.pumpWidget(_app(tx, w, const TransferSheet()));
    await tester.pumpAndSettle();
    // Point "to" back at Main.
    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Main').last);
    await tester.pumpAndSettle();

    await _keys(tester, '200');
    await tester.tap(find.text('Move money'));
    await tester.pump();
    expect(find.textContaining('different wallets'), findsOneWidget);
    expect(tx.transfers, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('refuses an empty amount', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final (tx, w) = await _providers();

    await tester.pumpWidget(_app(tx, w, const TransferSheet()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move money'));
    await tester.pump();
    expect(find.textContaining('amount'), findsOneWidget);
    expect(tx.transfers, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });
}
