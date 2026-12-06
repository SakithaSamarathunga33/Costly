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
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Profile extends ProfileService {
  bool failing = true;
  var loads = 0;

  @override
  Future<UserModel?> load() async {
    loads++;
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

  Future<void> pumpSplash(WidgetTester tester, _Profile service) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(390, 844));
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
    await tester.tap(find.text('Retry'));
    await tester.pump();

    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(service.loads, 2);
    expect(find.text('Retry'), findsNothing);
    expect(find.byType(SetupScreen), findsOneWidget);
  });
}
