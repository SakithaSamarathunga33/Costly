import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/sms_inbox_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/setup_screen.dart';
import 'package:expense_tracker/services/database_service.dart';
import 'package:expense_tracker/services/profile_service.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Database db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = await databaseFactoryMemory.openDatabase(sembastInMemoryDatabasePath);
    LocalDb.useDatabase(db);
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => TransactionProvider()),
        ChangeNotifierProvider(create: (_) => WalletProvider()),
        ChangeNotifierProvider(
            create: (_) => SmsInboxProvider(supported: false)),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const SetupScreen(),
        routes: {
          '/home_dashboard': (_) => const Scaffold(body: Text('HOME')),
        },
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  /// The country step, answered; Continue waits for an answer.
  Future<void> pickCountry(WidgetTester tester,
      [String name = 'Sri Lanka']) async {
    await tester.enterText(find.byType(TextField), name);
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Continue');
  }

  testWidgets('opens by saying the data stays on this phone', (tester) async {
    await pump(tester);

    expect(find.text('Welcome to Costly'), findsOneWidget);
    expect(find.textContaining('Your money stays on this phone. No account'),
        findsOneWidget);
    expect(find.text('Restore from a backup'), findsOneWidget);
  });

  testWidgets('warns about losing data before asking for details',
      (tester) async {
    await pump(tester);

    await tapText(tester, 'Get started');
    await pickCountry(tester);

    expect(find.text('Keep a backup'), findsOneWidget);
    expect(find.textContaining('nobody can get them back'), findsOneWidget);
    expect(find.text('Your name'), findsNothing);
  });

  testWidgets('back returns to the step before', (tester) async {
    await pump(tester);
    await tapText(tester, 'Get started');

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Costly'), findsOneWidget);
  });

  testWidgets('a blank name stays on the step and saves nothing',
      (tester) async {
    await pump(tester);
    await tapText(tester, 'Get started');
    await pickCountry(tester);
    await tapText(tester, 'I understand');

    await tapText(tester, 'Start using Costly');

    expect(find.text('Enter your name'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);
    expect(await tester.runAsync(() => ProfileService().load()), isNull);
  });

  testWidgets('finishing saves the profile and opens the app', (tester) async {
    await pump(tester);
    await tapText(tester, 'Get started');
    await pickCountry(tester);
    await tapText(tester, 'I understand');

    await tester.enterText(find.byType(TextField).first, 'Sam');
    await tester.pump();
    await tester.ensureVisible(find.text('Start using Costly'));
    await tester.tap(find.text('Start using Costly'));
    // The button spins while the database works, so pumpAndSettle never
    // settles; each round gives the database real time, then draws a frame.
    for (var i = 0; i < 100 && find.text('HOME').evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();

    expect(find.text('HOME'), findsOneWidget);
    final saved = await tester.runAsync(() => ProfileService().load());
    expect(saved?.name, 'Sam');
    expect((saved?.country, saved?.currency), ('LK', 'LKR'));
  });

  testWidgets('announces which step it is on', (tester) async {
    await pump(tester);

    expect(find.bySemanticsLabel('Step 1 of 4'), findsOneWidget);
    await tapText(tester, 'Get started');
    expect(find.bySemanticsLabel('Step 2 of 4'), findsOneWidget);
  });

  testWidgets('no step claims the backup is encrypted', (tester) async {
    await pump(tester);

    for (final next in ['Get started', 'country', 'I understand', null]) {
      expect(find.textContaining(RegExp('encrypt', caseSensitive: false)),
          findsNothing);
      if (next == 'country') {
        await pickCountry(tester);
      } else if (next != null) {
        await tapText(tester, next);
      }
    }
    expect(find.text('App lock'), findsOneWidget);
    expect(find.text('Currency'), findsOneWidget);
  });

  testWidgets('a new step title is a live region and the old one is silent',
      (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester);

    await tester.ensureVisible(find.text('Get started'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    // Mid-transition: both steps are on screen.
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text('Welcome to Costly'), findsOneWidget);
    expect(find.bySemanticsLabel('Welcome to Costly'), findsNothing);

    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.text('Where do you live?')),
        isSemantics(isHeader: true, isLiveRegion: true));
    handle.dispose();
  });

  testWidgets('the country must be chosen and suggests its currency',
      (tester) async {
    await pump(tester);
    await tapText(tester, 'Get started');
    await tapText(tester, 'Continue');
    expect(find.text('Where do you live?'), findsOneWidget,
        reason: 'no answer yet');

    await pickCountry(tester, 'Germany');
    await tapText(tester, 'I understand');
    expect(find.textContaining('(EUR)'), findsOneWidget);
  });
}
