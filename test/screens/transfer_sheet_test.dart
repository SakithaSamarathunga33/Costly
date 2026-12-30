import 'dart:async';

import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/transfer_sheet.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/services/wallet_service.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/inputs/amount_input.dart';
import 'package:expense_tracker/widgets/layout/app_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTx extends TransactionService {
  _FakeTx([this.rows = const []]);

  final List<TransactionModel> rows;
  bool fails = false;
  var _next = 0;

  @override
  Future<List<TransactionModel>> getTransactions(String userId) async =>
      List.of(rows);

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
  }) async {
    if (fails) throw Exception('disk full');
    return TransactionModel(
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
  }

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

Future<(TransactionProvider, WalletProvider)> _providers({
  int wallets = 2,
  _FakeTx? service,
}) async {
  final tx = TransactionProvider(service: service ?? _FakeTx());
  await tx.fetchTransactions('u1');
  final w = WalletProvider(service: _FakeWallets());
  await w.fetch('u1'); // creates Main
  if (wallets > 1) {
    await w.add(
      userId: 'u1',
      name: 'Cash',
      icon: 'payments',
      color: 1,
      openingBalance: 500,
    );
  }
  return (tx, w);
}

Widget _app(TransactionProvider tx, WalletProvider w, Widget home) =>
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider.value(value: tx),
        ChangeNotifierProvider.value(value: w),
      ],
      child: MaterialApp(theme: AppTheme.dark, home: home),
    );

Future<void> _keys(WidgetTester tester, String value) async {
  for (final k in value.split('')) {
    await tester.tap(
      find.descendant(of: find.byType(AmountKeypad), matching: find.text(k)),
    );
  }
  await tester.pump();
}

/// [text] in the figure's own error line, not in a toast at the top.
Finder _underFigure(String text) =>
    find.descendant(of: find.byType(AmountInput), matching: find.text(text));

/// A stored row, for wallets that start at 0 (Main) and 500 (Cash).
TransactionModel _row(
  String id,
  String type,
  double amount, {
  String? from,
  String? to,
}) =>
    TransactionModel(
      id: id,
      userId: 'u1',
      title: id,
      amount: amount,
      type: type,
      category: 'Other',
      date: DateTime(2026, 12, 1),
      walletId: from,
      toWalletId: to,
    );

Future<void> _open(
  WidgetTester tester,
  TransactionProvider tx,
  WalletProvider w,
  Widget sheet,
) async {
  await tester.binding.setSurfaceSize(const Size(800, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(_app(tx, w, sheet));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Real widths: the test font is about twice as wide, so what fits on one
    // line in the app would wrap here.
    for (final MapEntry(key: family, value: files) in const {
      'Inter': ['Inter-Regular', 'Inter-Medium', 'Inter-SemiBold'],
      'Geist': ['Geist-Regular', 'Geist-Medium', 'Geist-SemiBold'],
    }.entries) {
      final loader = FontLoader(family);
      for (final f in files) {
        loader.addFont(rootBundle.load('assets/fonts/$f.ttf'));
      }
      await loader.load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('starts from the default wallet into the other one and saves', (
    tester,
  ) async {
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
    expect(_underFigure('Pick two different wallets'), findsOneWidget);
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
    expect(_underFigure('Enter an amount above 0'), findsOneWidget);

    // Fixing the amount clears it.
    await _keys(tester, '5');
    expect(_underFigure('Enter an amount above 0'), findsNothing);
    expect(tx.transfers, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('says which wallet is From and which is To, with balances', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final (tx, w) = await _providers(
      service: _FakeTx([_row('pay', 'income', 2000.5)]),
    );
    await _open(tester, tx, w, const TransferSheet());

    expect(find.text('From'), findsOneWidget);
    expect(find.text('To'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^From wallet: Main, .*2,000\.50$')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^To wallet: Cash, .*500$')),
      findsOneWidget,
    );

    // Typing shows what each will hold.
    await _keys(tester, '200');
    expect(
      find.bySemanticsLabel(
        RegExp(r'^From wallet: Main, .*2,000\.50, .*1,800\.50 after this$'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(r'^To wallet: Cash, .*500, .*700 after this$'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('1,800.50'), findsOneWidget);
    expect(find.textContaining('700'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a wallet that would go below zero shows a minus', (
    tester,
  ) async {
    final (tx, w) = await _providers();
    await _open(tester, tx, w, const TransferSheet());
    await _keys(tester, '200');
    expect(find.textContaining(RegExp(r'^− .*200$')), findsOneWidget);
  });

  testWidgets('swap turns the transfer round', (tester) async {
    final (tx, w) = await _providers();
    await _open(tester, tx, w, const TransferSheet());

    await tester.tap(find.byType(CircleIconButton));
    await tester.pumpAndSettle();
    expect(tester.takeAnnouncements().map((a) => a.message),
        ['From Cash, to Main']);
    await _keys(tester, '200');
    await tester.tap(find.text('Move money'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));

    expect(tx.transfers.single.walletId, w.wallets.last.id);
    expect(tx.transfers.single.toWalletId, w.defaultWallet.id);
  });

  testWidgets('a refused key says why under the figure', (tester) async {
    final (tx, w) = await _providers();
    await _open(tester, tx, w, const TransferSheet());
    await _keys(tester, '1.234');
    expect(_underFigure('Up to 2 decimals'), findsOneWidget);
  });

  testWidgets('a failed save says so under the figure and can be retried', (
    tester,
  ) async {
    final service = _FakeTx();
    final (tx, w) = await _providers(service: service);
    await _open(tester, tx, w, const TransferSheet());
    await _keys(tester, '200');

    service.fails = true;
    await tester.tap(find.text('Move money'));
    await tester.pumpAndSettle();
    expect(tx.error, isNotNull);
    expect(_underFigure(tx.error!), findsOneWidget);

    service.fails = false;
    await tester.tap(find.text('Move money'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(tx.transfers, hasLength(1));
  });

  testWidgets('with one wallet it says a second is needed', (tester) async {
    final (tx, w) = await _providers(wallets: 1);
    await _open(tester, tx, w, const TransferSheet());
    expect(_underFigure('Add a second wallet to move money'), findsOneWidget);
  });

  testWidgets('editing counts the balances without the transfer itself', (
    tester,
  ) async {
    final (_, seed) = await _providers();
    final transfer = _row(
      't',
      'transfer',
      100,
      from: seed.defaultWallet.id,
      to: seed.wallets.last.id,
    );
    final (tx, w) = await _providers(
      service: _FakeTx([_row('pay', 'income', 1000), transfer]),
    );
    final semantics = tester.ensureSemantics();
    await _open(tester, tx, w, TransferSheet(initial: transfer));

    expect(
      find.bySemanticsLabel(
        RegExp(r'^From wallet: Main, .*1,000, .*900 after this$'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp(r'^To wallet: Cash, .*500, .*600 after this$'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('balances stay hidden while Home hides them', (tester) async {
    SharedPreferences.setMockInitialValues({'hide_balance': true});
    final (tx, w) = await _providers();
    await _open(tester, tx, w, const TransferSheet());
    await _keys(tester, '200');
    expect(find.textContaining('500'), findsNothing);
    expect(find.textContaining('700'), findsNothing);
    expect(find.textContaining('••••'), findsNWidgets(2));
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('fits a small phone at ${scale}x text, and with the keyboard', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final (tx, w) =
          await _providers(service: _FakeTx([_row('pay', 'income', 1000)]));
      await tester.pumpWidget(_app(tx, w, const TransferSheet()));
      await tester.pumpAndSettle();
      expect(find.byType(AmountKeypad), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (scale == 1) {
        final view = tester.getRect(find.byType(SingleChildScrollView).first);
        // The below-zero line takes some room; To can still be told.
        await _keys(tester, '2000');
        expect(find.textContaining('below zero'), findsOneWidget);
        expect(tester.getRect(find.text('Cash')).bottom,
            lessThanOrEqualTo(view.bottom));
        // Without it both wallets are in view, balances included.
        await tester.tap(find.byIcon(Symbols.backspace_rounded));
        await tester.pump();
        expect(tester.getRect(find.textContaining('700')).bottom,
            lessThanOrEqualTo(view.bottom));
      }

      // Writing the note: the phone's keyboard takes the keypad's place.
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      expect(find.byType(AmountKeypad), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the saved transfer is not counted twice as the sheet closes',
      (tester) async {
    final (tx, w) = await _providers();
    await _open(tester, tx, w, const SizedBox());
    unawaited(tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => const TransferSheet())));
    await tester.pumpAndSettle();
    await _keys(tester, '200');
    await tester.tap(find.text('Move money'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tx.transfers, hasLength(1));
    expect(find.textContaining('700'), findsOneWidget);
    expect(find.textContaining('900'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('picking a wallet changes only that side', (tester) async {
    final (tx, w) = await _providers();
    await w.add(
        userId: 'u1',
        name: 'Bank',
        icon: 'payments',
        color: 1,
        openingBalance: 90);
    await _open(tester, tx, w, const TransferSheet());
    await tester.tap(find.text('Cash'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bank'));
    await tester.pumpAndSettle();
    expect(find.text('Main'), findsOneWidget);
    expect(find.text('Bank'), findsOneWidget);
    expect(find.text('Cash'), findsNothing);
  });

  testWidgets('a transfer from before wallets edits as the default wallet',
      (tester) async {
    final (_, seed) = await _providers();
    final transfer = _row('t', 'transfer', 100, to: seed.wallets.last.id);
    final (tx, w) = await _providers(service: _FakeTx([transfer]));
    await _open(tester, tx, w, TransferSheet(initial: transfer));
    expect(find.text('Main'), findsOneWidget);
    expect(find.textContaining('600'), findsOneWidget);
  });

  testWidgets('the date picker opens on a transfer dated ahead',
      (tester) async {
    final transfer = _row('t', 'transfer', 100)
        .copyWith(date: DateTime.now().add(const Duration(days: 3)));
    final (tx, w) = await _providers();
    await _open(tester, tx, w, TransferSheet(initial: transfer));
    await tester.tap(find.byIcon(Symbols.calendar_today_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape scrolls the keypad instead of overflowing',
      (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (tx, w) = await _providers();
    await tester.pumpWidget(_app(tx, w, const TransferSheet()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
        find.descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(AmountKeypad)),
        findsOneWidget);

    // An error brings the figure back into view.
    await tester.ensureVisible(find.text('0').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move money'));
    await tester.pumpAndSettle();
    expect(
        _underFigure('Enter an amount above 0').hitTestable(), findsOneWidget);
  });

  testWidgets('names the date for a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    final (tx, w) = await _providers();
    await _open(tester, tx, w, const TransferSheet());
    expect(find.bySemanticsLabel('Date: Today'), findsOneWidget);
    semantics.dispose();
  });

  group('below zero', () {
    testWidgets('warns under From, reads it out and still saves',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final (tx, w) =
          await _providers(service: _FakeTx([_row('pay', 'income', 100)]));
      await _open(tester, tx, w, const TransferSheet());

      // Down to exactly zero is fine.
      await _keys(tester, '100');
      expect(find.textContaining('below zero'), findsNothing);

      await _keys(tester, '0');
      final warning = find.text('Main will go below zero');
      expect(warning, findsOneWidget);
      expect(tester.getSemantics(warning),
          isSemantics(label: 'Main will go below zero', isLiveRegion: true));
      final colors = AppTheme.dark.extension<AppColors>()!;
      expect(tester.widget<Text>(warning).style!.color, colors.warning);
      expect(
          tester
              .widget<Text>(find.textContaining(RegExp(r'^− .*900$')))
              .style!
              .color,
          colors.warning);
      // It belongs to From, so it sits above To.
      expect(tester.getRect(warning).bottom,
          lessThan(tester.getRect(find.text('To')).top));

      await tester.tap(find.text('Move money'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(tx.transfers.single.amount, 1000);
      semantics.dispose();
    });

    testWidgets('says stays when the wallet is already there', (tester) async {
      final (tx, w) =
          await _providers(service: _FakeTx([_row('buy', 'expense', 300)]));
      await _open(tester, tx, w, const TransferSheet());
      expect(find.textContaining('below zero'), findsNothing);
      await _keys(tester, '50');
      expect(find.text('Main will stay below zero'), findsOneWidget);
    });

    testWidgets('never warns about To, or while balances are hidden',
        (tester) async {
      final rows = [_row('buy', 'expense', 300)];
      final (tx, w) = await _providers(service: _FakeTx(rows));
      await _open(tester, tx, w, const TransferSheet());
      // Cash (500) into Main (-300): Main stays negative but is receiving.
      await tester.tap(find.byType(CircleIconButton));
      await tester.pumpAndSettle();
      await _keys(tester, '50');
      expect(find.textContaining('below zero'), findsNothing);

      SharedPreferences.setMockInitialValues({'hide_balance': true});
      await tester.pumpWidget(const SizedBox());
      final (tx2, w2) = await _providers(service: _FakeTx(rows));
      await _open(tester, tx2, w2, const TransferSheet());
      await _keys(tester, '50');
      expect(find.textContaining('below zero'), findsNothing);
    });
  });
}
