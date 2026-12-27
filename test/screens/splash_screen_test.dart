import 'dart:async';

import 'package:expense_tracker/models/user_model.dart';
import 'package:expense_tracker/providers/profile_provider.dart';
import 'package:expense_tracker/providers/transaction_provider.dart';
import 'package:expense_tracker/providers/wallet_provider.dart';
import 'package:expense_tracker/screens/setup_screen.dart';
import 'package:expense_tracker/screens/splash_screen.dart';
import 'package:expense_tracker/services/profile_service.dart';
import 'package:expense_tracker/services/transaction_service.dart';
import 'package:expense_tracker/services/wallet_service.dart';
import 'package:expense_tracker/models/transaction_model.dart';
import 'package:expense_tracker/models/wallet_model.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/layout/moon_sky.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Profile extends ProfileService {
  bool failing = true;
  var loads = 0;

  /// Set to hold the load open, as a slow phone would.
  Completer<void>? gate;

  @override
  Future<UserModel?> load() async {
    loads++;
    await gate?.future;
    if (failing) throw Exception('disk');
    return null; // recovered, and a fresh install
  }
}

class _NoRows extends TransactionService {
  @override
  Future<List<TransactionModel>> getTransactions(String userId) async => [];
}

class _NoWallets extends WalletService {
  @override
  Future<List<WalletModel>> getAll(String userId) async => [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpSplash(WidgetTester tester, _Profile service,
      {Size size = const Size(390, 844),
      double textScale = 1,
      bool still = false}) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(
            create: (_) => ProfileProvider(service: service)),
        ChangeNotifierProvider(
            create: (_) => TransactionProvider(service: _NoRows())),
        ChangeNotifierProvider(
            create: (_) => WalletProvider(service: _NoWallets())),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        home: const CostlySplashScreen(),
        builder: (_, child) => MediaQuery(
            data: MediaQueryData(
                size: size,
                textScaler: TextScaler.linear(textScale),
                disableAnimations: still),
            child: child!),
      ),
    ));
  }

  testWidgets('a profile that cannot be read shows Retry, never setup',
      (tester) async {
    final service = _Profile();
    await pumpSplash(tester, service);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(SetupScreen), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text("Couldn't open your data"), findsOneWidget);
  });

  testWidgets('Retry loads again and carries on once the disk answers',
      (tester) async {
    final service = _Profile();
    await pumpSplash(tester, service);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Retry'), findsOneWidget);

    service.failing = false;
    // Twice in one frame must still load once.
    await tester.tap(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pump();

    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(service.loads, 2);
    expect(find.text('Retry'), findsNothing);
    expect(find.byType(SetupScreen), findsOneWidget);
  });

  test('the moon is full only once everything has loaded', () {
    double lit(double intro, double wait, double ready) =>
        CostlySplashScreen.litFor(intro, wait, ready);
    expect(lit(0, 0, 0), lessThan(0.05), reason: 'opens as a crescent');
    expect(lit(1, 0, 0), greaterThan(lit(0.5, 0, 0)));
    expect(lit(1, 1, 0), lessThan(0.9), reason: 'however long it takes');
    expect(lit(1, 0.3, 1), 1);
  });

  test('the moon is the size of the one on Home', () {
    const phone = Size(390, 844);
    expect(CostlySplashScreen.moonRect(phone).size,
        within(distance: 0.01, from: MoonSky.moonRect(390, 0).size));
  });

  testWidgets('says Almost ready on a slow load, never that data is secured',
      (tester) async {
    final service = _Profile()
      ..failing = false
      ..gate = Completer<void>();
    await pumpSplash(tester, service);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Loading your finances'), findsOneWidget);
    expect(find.textContaining(RegExp('secur|encrypt', caseSensitive: false)),
        findsNothing);

    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Almost ready'), findsOneWidget);
    expect(find.byType(SetupScreen), findsNothing);

    service.gate!.complete();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(SetupScreen), findsOneWidget);
  });

  testWidgets('fits a landscape phone and 2x text', (tester) async {
    for (final size in const [Size(360, 640), Size(780, 360)]) {
      await pumpSplash(tester, _Profile(), size: size, textScale: 2);
      await tester.pump(const Duration(milliseconds: 1800));
      expect(tester.takeException(), isNull, reason: '$size');
      await tester.pump(const Duration(seconds: 4));
      expect(tester.takeException(), isNull, reason: 'Retry at $size');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('with animations off it hands over at once, without a glide',
      (tester) async {
    await pumpSplash(tester, _Profile()..failing = false, still: true);
    await tester.pump();
    expect(find.text('Costly'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SetupScreen), findsOneWidget);
  });

  testWidgets(
      'the next screen is built at rest, and unseen until the glide ends',
      (tester) async {
    await pumpSplash(tester, _Profile()..failing = false);
    var built = false;
    for (var i = 0; i < 60 && !built; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      built = find.byType(SetupScreen).evaluate().isNotEmpty;
    }
    expect(built, isTrue);
    double shown() => tester
        .widget<FadeTransition>(find
            .ancestor(
                of: find.byType(SnapshotWidget),
                matching: find.byType(FadeTransition))
            .first)
        .opacity
        .value;
    bool awake() =>
        TickerMode.valuesOf(tester.element(find.byType(SetupScreen))).enabled;

    await tester.pump(const Duration(milliseconds: 600));
    expect((shown(), awake()), (0, false), reason: 'the moon glides alone');
    expect(find.text('Get started').hitTestable(), findsNothing,
        reason: 'a page nobody can see takes no taps');
    await tester.pump(const Duration(milliseconds: 600));
    expect(shown(), greaterThan(0));
    expect(awake(), isFalse, reason: 'a still picture while it fades in');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect((shown(), awake()), (1, true));
    expect(find.text('Get started').hitTestable(), findsOneWidget);
  });
}
