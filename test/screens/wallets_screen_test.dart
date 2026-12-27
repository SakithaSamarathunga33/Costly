import 'package:expense_tracker/providers/bank_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/recurring_transaction_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/wallets_screen.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/services/wallet_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/feedback/app_fab.dart';
import 'package:expense_tracker/widgets/money/wallets_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:material_symbols_icons/symbols.dart';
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
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => BankProvider()),
        ChangeNotifierProvider(
            create: (_) => SmsInboxProvider(supported: false)),
        ChangeNotifierProvider.value(value: tx),
        ChangeNotifierProvider.value(value: w),
      ],
      child: MaterialApp(theme: AppTheme.dark, home: home),
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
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
    // Total = 1,450, the figure in the header.
    expect(find.text('\$ 1,450'), findsOneWidget);
    expect(find.bySemanticsLabel('Transfer'), findsOneWidget);
    expect(find.text('2 of $kMaxWallets wallets'), findsOneWidget);

    // A card still opens the editor.
    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    expect(find.text('Edit wallet'), findsOneWidget);
  });

  // A short balance once left its row's delete button floating
  // further left than a long one's, so the trailing column zig-zagged.
  testWidgets('every card ends its delete on one column', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await w.add(
        userId: 'u1',
        name: 'Savings',
        icon: 'savings',
        color: 1,
        openingBalance: 1234567.5);
    await tester.pumpWidget(_app(tx, w, const WalletsScreen()));
    await tester.pump(const Duration(seconds: 1));

    for (final icon in [Symbols.delete_rounded]) {
      final xs = tester
          .widgetList(find.byIcon(icon))
          .map((i) => tester.getTopRight(find.byWidget(i)).dx)
          .toSet();
      expect(xs, hasLength(1), reason: '$icon at $xs');
    }
  });

  testWidgets('a long balance leaves the name readable on a 360px phone at 2x',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await w.add(
        userId: 'u1',
        name: 'Savings',
        icon: 'savings',
        color: 1,
        openingBalance: 1234567.5);
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.linear(2)),
      child: _app(tx, w, const WalletsScreen()),
    ));
    await tester.pump(const Duration(seconds: 1));

    final main = tester.renderObject<RenderParagraph>(find.text('Main'));
    expect(main.didExceedMaxLines, isFalse, reason: 'name cut to "M…"');
  });

  testWidgets('deleting a wallet warns how many transfers will be deleted',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider.value(value: tx),
        ChangeNotifierProvider.value(value: w),
        ChangeNotifierProvider(create: (_) => RecurringTransactionProvider()),
      ],
      child: MaterialApp(theme: AppTheme.dark, home: const WalletsScreen()),
    ));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.bySemanticsLabel('Delete Cash'));
    await tester.pumpAndSettle();

    // The Main -> Cash transfer folds onto one wallet and goes.
    expect(find.textContaining('1 transfer between them will be deleted'),
        findsOneWidget);
    handle.dispose();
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

  testWidgets('the Home card masks balances when the balance is hidden',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
        _app(tx, w, const Scaffold(body: WalletsCard(hidden: true))));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('\$ 800'), findsNothing);
    expect(find.text('\$ 650'), findsNothing);
    expect(find.text('\$ ••••'), findsNWidgets(2));
  });

  testWidgets('the Home card fits a 360px phone at 2x text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_app(
        tx,
        w,
        const MediaQuery(
          data: MediaQueryData(
              size: Size(360, 780), textScaler: TextScaler.linear(2)),
          child: Scaffold(body: WalletsCard()),
        )));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(find.text('\$ 800'), findsOneWidget);
  });

  testWidgets('Home shows three wallets and a "more" tile past four',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final n in ['Card', 'Savings', 'Travel', 'Gifts']) {
      await w.add(
          userId: 'u1', name: n, icon: 'payments', color: 1, openingBalance: 0);
    }
    await tester.pumpWidget(_app(tx, w, const Scaffold(body: WalletsCard())));
    await tester.pump(const Duration(seconds: 1));
    // 6 wallets: Main, Cash, Card on Home, then "+3 more".
    expect(find.text('Main'), findsOneWidget);
    expect(find.text('Card'), findsOneWidget);
    expect(find.text('Savings'), findsNothing);
    expect(find.text('+3 more'), findsOneWidget);
  });

  testWidgets('four wallets all fit without a "more" tile', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final n in ['Card', 'Savings']) {
      await w.add(
          userId: 'u1', name: n, icon: 'payments', color: 1, openingBalance: 0);
    }
    await tester.pumpWidget(_app(tx, w, const Scaffold(body: WalletsCard())));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('more'), findsNothing);
    expect(find.text('Savings'), findsOneWidget);
  });

  testWidgets('at the limit the Wallets screen says so instead of adding',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    while (w.canAdd) {
      await w.add(
          userId: 'u1',
          name: 'W${w.wallets.length}',
          icon: 'payments',
          color: 1,
          openingBalance: 0);
    }
    await tester.pumpWidget(_app(tx, w, const WalletsScreen()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('$kMaxWallets of $kMaxWallets wallets'), findsOneWidget);
    await tester.tap(find.byType(AppFab));
    await tester.pump();
    expect(find.text('New wallet'), findsNothing, reason: 'no editor opens');
    expect(find.textContaining('up to $kMaxWallets wallets'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the current balance field accepts a minus sign', (tester) async {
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
