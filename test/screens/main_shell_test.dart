import 'package:expense_tracker/screens/main_shell.dart';
import 'package:expense_tracker/services/quick_add.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/widgets/glass_bottom_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stand-in tab: a counter, so a test can tell a kept tab from a rebuilt one.
class _Counter extends StatefulWidget {
  const _Counter(this.name, {super.key});
  final String name;
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var _n = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${widget.name} $_n'),
            TextButton(
              onPressed: () => setState(() => _n++),
              child: Text('bump ${widget.name}'),
            ),
            TextButton(
              onPressed: () => TabSwitcher.maybeOf(context)?.select(1),
              child: Text('jump from ${widget.name}'),
            ),
          ]),
        ),
      );
}

Widget _app({int initialIndex = 0}) => MaterialApp(
      theme: AppTheme.dark,
      home: MainShell(
        initialIndex: initialIndex,
        tabs: const [
          _Counter('home', key: ValueKey('t0')),
          _Counter('activity', key: ValueKey('t1')),
          _Counter('analytics', key: ValueKey('t2')),
          _Counter('profile', key: ValueKey('t3')),
        ],
      ),
    );

Future<void> _settle(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 1));

void main() {
  testWidgets('a visited tab keeps its state across switches', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(find.text('bump home'));
    await tester.pump();
    expect(find.text('home 1'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Analytics'));
    await _settle(tester);
    await tester.tap(find.bySemanticsLabel('Home'));
    await _settle(tester);

    expect(find.text('home 1'), findsOneWidget);
  });

  testWidgets('a tab is not built until it is first visited', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    expect(find.byKey(const ValueKey('t2'), skipOffstage: false), findsNothing);

    await tester.tap(find.bySemanticsLabel('Analytics'));
    await _settle(tester);
    expect(find.byKey(const ValueKey('t2')), findsOneWidget);
  });

  testWidgets('hidden tabs have their tickers turned off', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);
    await tester.tap(find.bySemanticsLabel('Profile'));
    await _settle(tester);

    final home =
        tester.element(find.byKey(const ValueKey('t0'), skipOffstage: false));
    final profile = tester.element(find.byKey(const ValueKey('t3')));
    expect(TickerMode.valuesOf(home).enabled, isFalse);
    expect(TickerMode.valuesOf(profile).enabled, isTrue);
  });

  testWidgets('the nav bar sits inside a Material', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);
    expect(
      find.ancestor(
          of: find.byType(GlassBottomNav), matching: find.byType(Material)),
      findsWidgets,
    );
  });

  testWidgets('TabSwitcher lets a screen change tab', (tester) async {
    await tester.pumpWidget(_app());
    await _settle(tester);

    await tester.tap(find.text('jump from home'));
    await _settle(tester);
    expect(find.text('activity 0'), findsOneWidget);
  });

  testWidgets('back on another tab goes Home, back on Home exits',
      (tester) async {
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        calls.add(call.method);
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(_app(initialIndex: 2));
    await _settle(tester);

    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text('home 0'), findsOneWidget);
    expect(calls, isNot(contains('SystemNavigator.pop')));

    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(calls, contains('SystemNavigator.pop'));
  });

  testWidgets('a tab that claims back keeps the shell on that tab',
      (tester) async {
    var handled = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: MainShell(
        initialIndex: 1,
        tabs: [
          const _Counter('home'),
          Builder(
            builder: (context) => PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                handled++;
                TabSwitcher.maybeOf(context)?.claimBack();
              },
              child: const _Counter('activity'),
            ),
          ),
          const _Counter('analytics'),
          const _Counter('profile'),
        ],
      ),
    ));
    await _settle(tester);

    await tester.binding.handlePopRoute();
    await _settle(tester);

    expect(handled, 1);
    expect(find.text('activity 0'), findsOneWidget);
  });

  testWidgets('switching tab takes focus away from the hidden tab',
      (tester) async {
    final search = FocusNode();
    addTearDown(search.dispose);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: MainShell(
        tabs: [
          Scaffold(body: TextField(focusNode: search, autofocus: true)),
          const _Counter('activity'),
          const _Counter('analytics'),
          const _Counter('profile'),
        ],
      ),
    ));
    await _settle(tester);
    expect(search.hasFocus, isTrue);

    await tester.tap(find.bySemanticsLabel('Profile'));
    await _settle(tester);

    expect(search.hasFocus, isFalse);
  });

  group('quick add from the home widget', () {
    Widget app() => MaterialApp(
          theme: AppTheme.dark,
          home: const MainShell(tabs: [
            _Counter('home'),
            _Counter('activity'),
            _Counter('analytics'),
            _Counter('profile'),
          ]),
          routes: {
            '/add_expense': (_) => const Scaffold(body: Text('add sheet')),
          },
        );

    tearDown(() => QuickAdd.requested.value = false);

    testWidgets('a request made before the shell exists opens the add sheet',
        (tester) async {
      QuickAdd.requested.value = true;
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text('add sheet'), findsOneWidget);
      expect(QuickAdd.requested.value, isFalse);
    });

    testWidgets('a request while the shell is open opens the add sheet',
        (tester) async {
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text('add sheet'), findsNothing);

      QuickAdd.requested.value = true;
      await tester.pumpAndSettle();
      expect(find.text('add sheet'), findsOneWidget);
    });
  });
}
