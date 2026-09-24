import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/providers/auth_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/wallets_screen.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/services/wallet_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/app_fab.dart';
import 'package:expense_tracker/widgets/money/wallets_card.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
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
        walletId: walletId,
        toWalletId: toWalletId,
      );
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

  @override
  Future<void> update(WalletModel wallet) async {}
  @override
  Future<void> delete(String id) async => stored.removeWhere((w) => w.id == id);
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

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  late TransactionProvider tx;
  late WalletProvider w;

  setUp(() async {
    tx = TransactionProvider(service: _FakeTx());
    w = WalletProvider(service: _FakeWallets());
    await w.fetch('u1');
    await w.add(
        userId: 'u1',
        name: 'Cash',
        icon: 'payments',
        color: 1,
        openingBalance: 500);
    final today = DateTime.now();
    await tx.addIncome(
        userId: 'u1',
        title: 'Pay',
        amount: 1000,
        category: 'Salary',
        date: today);
    await tx.addExpense(
        userId: 'u1',
        title: 'Tea',
        amount: 50,
        category: 'Food',
        date: today,
        walletId: w.wallets.last.id);
    await tx.addTransfer(
        userId: 'u1',
        fromWalletId: w.defaultWallet.id,
        toWalletId: w.wallets.last.id,
        amount: 200,
        date: today);
  });

  testWidgets('lists each wallet with its balance and marks the default',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(tx, w, const WalletsScreen()));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Main'), findsOneWidget);
    expect(find.text('Cash'), findsOneWidget);
    expect(find.text('Default'), findsOneWidget);
    // Main: 1000 income − 200 out. Cash: 500 opening − 50 + 200 in.
    expect(find.text('\$ 800'), findsOneWidget);
    expect(find.text('\$ 650'), findsOneWidget);
    // Total = 1,450.
    expect(find.text('\$ 1,450'), findsOneWidget);
  });

  testWidgets('the Home card shows the same balances', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(tx, w, const Scaffold(body: WalletsCard())));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('\$ 800'), findsOneWidget);
    expect(find.text('\$ 650'), findsOneWidget);
    expect(find.text('Transfer'), findsOneWidget);
  });

  testWidgets('the opening balance field accepts a minus sign', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(tx, w, const WalletsScreen()));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(AppFab));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.widgetWithText(TextField, '0'));
    expect(field.keyboardType.signed, isTrue);
  });
}
