import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/main.dart';
import 'package:expense_tracker/providers/theme_provider.dart';
import 'package:expense_tracker/screens/splash_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {});

  testWidgets('App smoke test', (WidgetTester tester) async {
    final themeProvider = ThemeProvider();
    await tester.pumpWidget(ExpenseTrackerApp(themeProvider: themeProvider));
    // Basic smoke test — the splash opens first, with the name.
    expect(find.byType(CostlySplashScreen), findsOneWidget);
    expect(find.text('Costly'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
  });
}
