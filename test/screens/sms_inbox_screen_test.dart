import 'package:expense_tracker/main.dart' show generateRoute;
import 'package:expense_tracker/models/sms_item.dart';
import 'package:expense_tracker/providers/budget_provider.dart';
import 'package:expense_tracker/providers/category_provider.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/sms_inbox_screen.dart';
import 'package:expense_tracker/services/sms_inbox_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/money/bank_logo.dart';
import 'package:expense_tracker/widgets/money/shop_logo.dart';
import 'package:expense_tracker/widgets/transactions/transaction_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// In-memory store, so the screen test needs no database.
class _MemoryInbox extends SmsInboxService {
  final items = <String, SmsItem>{};

  @override
  Future<List<SmsItem>> getAll() async => items.values.toList();

  @override
  Future<void> addNew(List<SmsItem> found) async {
    for (final i in found) {
      items.putIfAbsent(i.id, () => i);
    }
  }

  @override
  Future<void> setStatusMany(List<String> ids, SmsStatus status) async {
    for (final id in ids) {
      await setStatus(id, status);
    }
  }

  @override
  Future<void> setStatus(String id, SmsStatus status) async {
    final i = items[id]!;
    items[id] = SmsItem(
      id: i.id,
      bank: i.bank,
      type: i.type,
      amount: i.amount,
      currency: i.currency,
      title: i.title,
      date: i.date,
      account: i.account,
      status: status,
      confident: i.confident,
    );
  }
}

void main() {
  late _MemoryInbox store;
  late SmsInboxProvider inbox;
  Object? pushedDraft;

  Future<void> pumpScreen(WidgetTester tester,
      {double textScale = 1,
      String bocAmount = '100.00',
      String merchant = 'CARAVAN FRESH - WELLAMPITIYA',
      double? lkrRate = 0.0033,
      bool realRoutes = false}) async {
    // A profile with no user is in USD, so these LKR alerts are foreign.
    SharedPreferences.setMockInitialValues({
      'sms_enabled': true,
      if (lkrRate != null) 'fx_rate_LKR_USD': lkrRate,
    });
    store = _MemoryInbox();
    final now = DateTime.now();
    inbox = SmsInboxProvider(
      supported: true,
      service: store,
      requestPermission: () async => true,
      reader: (_) async => [
        RawSms(
            'BOC',
            'POS/ATM Transaction Rs $bocAmount From A/C No XXXXXXXXXX123. Balance available Rs 296.93',
            now.subtract(const Duration(hours: 1))),
        RawSms(
            'PABC ALERTS',
            'Yr A/C **5555 Debited  Rs. 1,380.00: [PRCR      $merchant LK] on '
                '${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')} 08:48:23',
            now.subtract(const Duration(hours: 2))),
      ],
    );
    await inbox.load();
    await inbox.scan();
    pushedDraft = null;

    // A phone-sized screen, so the rows sit below the switch card in view.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => TransactionProvider()),
        ChangeNotifierProvider.value(value: inbox),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
      ],
      child: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const SmsInboxScreen(),
          onGenerateRoute: realRoutes
              ? generateRoute
              : (settings) => MaterialPageRoute(
                    builder: (ctx) {
                      pushedDraft = settings.arguments;
                      return Scaffold(
                        body: TextButton(
                          onPressed: () => Navigator.pop(
                            ctx,
                            TransactionFormResult(
                              title: 'CARAVAN FRESH',
                              amount: 1380,
                              type: 'expense',
                              category: 'Food',
                              date: DateTime.now(),
                              notes: '',
                              tags: const [],
                              walletId: 'w1',
                            ),
                          ),
                          child: const Text('save'),
                        ),
                      );
                    },
                  ),
        ),
      ),
    ));
    await tester.pump();
  }

  testWidgets('lists the parsed bank transactions under the switch',
      (tester) async {
    await pumpScreen(tester);
    expect(find.text('Read bank SMS'), findsOneWidget);
    expect(find.text('POS/ATM Transaction'), findsOneWidget);
    expect(find.text('CARAVAN FRESH - WELLAMPITIYA'), findsOneWidget);
    expect(find.textContaining('Pan Asia Bank'), findsOneWidget);
  });

  testWidgets('alerts sit on the page under "N to review" and Ignore all',
      (tester) async {
    await pumpScreen(tester);
    expect(find.text('From bank SMS'), findsOneWidget);
    expect(find.text('2 to review'), findsOneWidget);
    expect(find.text('Ignore all'), findsOneWidget);
    expect(find.text('Add'), findsNWidgets(2));
  });

  testWidgets('Add opens the sheet with a draft and clears the row on save',
      (tester) async {
    await pumpScreen(tester);
    // Below the fold under the taller Aurora header.
    await tester.ensureVisible(find.text('CARAVAN FRESH - WELLAMPITIYA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CARAVAN FRESH - WELLAMPITIYA'));
    await tester.pumpAndSettle();

    final sms = pushedDraft as SmsDraft;
    final draft = sms.transaction;
    // Converted at the saved LKR rate; the note says what was charged.
    expect(draft.amount, 4.55);
    expect(draft.notes, 'Charged LKR 1380.00');
    expect(sms.foreign?.rate, 0.0033);
    expect(draft.type, 'expense');
    expect(draft.title, 'CARAVAN FRESH - WELLAMPITIYA');

    await tester.tap(find.text('save'));
    await tester.pumpAndSettle();
    expect(find.text('CARAVAN FRESH - WELLAMPITIYA'), findsNothing);
    final pabc = inbox.pending; // only BOC is left
    expect(pabc.single.bank, 'BOC');
    expect(
        await inbox
            .walletFor(store.items.values.firstWhere((i) => i.bank == 'PABC')),
        'w1');
  });

  // Through the app's own routes, not a stub: the real sheet route once
  // dropped its arguments, so the form opened empty.
  testWidgets('Add fills the real add sheet with the alert', (tester) async {
    await pumpScreen(tester, realRoutes: true);
    await tester.ensureVisible(find.text('CARAVAN FRESH - WELLAMPITIYA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CARAVAN FRESH - WELLAMPITIYA'));
    await tester.pumpAndSettle();

    expect(find.text('Add Transaction'), findsOneWidget);
    // The amount card draws whole and cents apart: "4" ".55".
    expect(find.text('4'), findsWidgets);
    expect(find.text('.55'), findsOneWidget);
    final note = tester.widget<EditableText>(find.byType(EditableText));
    expect(note.controller.text, 'CARAVAN FRESH - WELLAMPITIYA');
    expect(find.textContaining('LKR 1,380.00 at'), findsOneWidget);
  });

  testWidgets('a foreign alert asks for the rate once, then converts',
      (tester) async {
    await pumpScreen(tester, lkrRate: null);
    await tester.ensureVisible(find.text('CARAVAN FRESH - WELLAMPITIYA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CARAVAN FRESH - WELLAMPITIYA'));
    await tester.pumpAndSettle();

    expect(pushedDraft, isNull);
    expect(find.text('1 LKR in USD'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '0.004');
    await tester.pump();
    expect(find.text('LKR 1,380.00 is about USD 5.52'), findsOneWidget);
    await tester.tap(find.text('Use this rate'));
    await tester.pumpAndSettle();

    expect((pushedDraft as SmsDraft).transaction.amount, 5.52);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('fx_rate_LKR_USD'), 0.004);
  });

  testWidgets('closing the rate sheet opens nothing', (tester) async {
    await pumpScreen(tester, lkrRate: null);
    await tester.ensureVisible(find.text('CARAVAN FRESH - WELLAMPITIYA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CARAVAN FRESH - WELLAMPITIYA'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20)); // the scrim
    await tester.pumpAndSettle();
    expect(pushedDraft, isNull);
    expect(find.text('CARAVAN FRESH - WELLAMPITIYA'), findsOneWidget);
  });

  testWidgets('backing out of the sheet keeps the row', (tester) async {
    await pumpScreen(tester);
    await tester.ensureVisible(find.text('POS/ATM Transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('POS/ATM Transaction'));
    await tester.pumpAndSettle();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.text('POS/ATM Transaction'), findsOneWidget);
  });

  testWidgets('swipe ignores a row', (tester) async {
    await pumpScreen(tester);
    await tester.ensureVisible(find.text('POS/ATM Transaction'));
    await tester.pumpAndSettle();
    await tester.drag(find.text('POS/ATM Transaction'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('POS/ATM Transaction'), findsNothing);
    expect(store.items.values.firstWhere((i) => i.bank == 'BOC').status,
        SmsStatus.ignored);
    expect(find.text('Undo'), findsOneWidget, reason: 'toast survives the row');
    await tester.pump(const Duration(seconds: 6)); // let the toast go
  });

  testWidgets('ignore all clears the list after a confirm, with Undo',
      (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text('Ignore all'));
    await tester.pumpAndSettle();
    // The confirm sheet's button, drawn after (above) the list's.
    await tester.tap(find.text('Ignore all').last);
    // Not pumpAndSettle: the Undo toast animates for seconds.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(inbox.pending, isEmpty);
    expect(find.text('Undo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('the auto-add switch says when no wallet is linked yet',
      (tester) async {
    await pumpScreen(tester);
    expect(find.text('Add automatically to linked wallets'), findsOneWidget);
    expect(find.text('Link a wallet'), findsOneWidget);
  });

  testWidgets('no overflow at 2x text, even with a six-figure amount',
      (tester) async {
    await pumpScreen(tester, textScale: 2, bocAmount: '125,000.50');
    // The header above the list can scroll too.
    await tester.scrollUntilVisible(find.text('POS/ATM Transaction'), 200,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('POS/ATM Transaction'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an alert from a known shop shows its mark, others the bank',
      (tester) async {
    await pumpScreen(tester, merchant: 'ANTHROPIC* CLAUDE SUB');
    expect(tester.widget<ShopLogo>(find.byType(ShopLogo)).shop.key, 'claude');
    expect(find.byType(BankLogo), findsOneWidget);
    expect(find.textContaining('Pan Asia Bank'), findsOneWidget);
  });
}
