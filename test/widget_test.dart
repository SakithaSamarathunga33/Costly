import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/main.dart';
import 'package:expense_tracker/providers/theme_provider.dart';
import 'package:expense_tracker/widgets/brand_mark.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  testWidgets('App smoke test', (WidgetTester tester) async {
    final themeProvider = ThemeProvider();
    await tester.pumpWidget(ExpenseTrackerApp(themeProvider: themeProvider));
    // Basic smoke test — the splash shows the brand mark and nothing else.
    expect(find.byType(BrandMark), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
  });
}
