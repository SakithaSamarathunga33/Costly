import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expense_tracker/theme/app_colors.dart';
import 'package:expense_tracker/theme/app_theme.dart';
import 'package:expense_tracker/utils/top_toast.dart';
import 'package:expense_tracker/widgets/feedback/tappable.dart';
import 'package:material_symbols_icons/symbols.dart';

void main() {
  testWidgets('toast is a surface card with a tinted glyph per kind',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: Column(children: [
            TextButton(
                onPressed: () => showTopToast(context, 'Saved ok'),
                child: const Text('ok')),
            TextButton(
                onPressed: () => showTopToast(context, 'Boom', isError: true),
                child: const Text('err')),
          ]),
        ),
      ),
    ));
    final colors = AppColors.light();

    await tester.tap(find.text('ok'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Saved ok'), findsOneWidget);
    var box = tester.widget<Container>(find
        .ancestor(of: find.text('Saved ok'), matching: find.byType(Container))
        .first);
    expect((box.decoration as BoxDecoration).color, colors.surface);
    expect(tester.widget<Icon>(find.byIcon(Symbols.check_circle_rounded)).color,
        colors.income);

    await tester.tap(find.text('err'));
    await tester.pump(const Duration(milliseconds: 400));
    box = tester.widget<Container>(find
        .ancestor(of: find.text('Boom'), matching: find.byType(Container))
        .first);
    expect((box.decoration as BoxDecoration).color, colors.surface);
    expect(tester.widget<Icon>(find.byIcon(Symbols.error_rounded)).color,
        colors.danger);

    await tester.pump(const Duration(seconds: 9));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets(
      'toast is a live region; errors outlast other toasts and Undo is a 48dp button',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: Column(children: [
            TextButton(
                onPressed: () => showTopToast(context, 'Boom', isError: true),
                child: const Text('err')),
            TextButton(
                onPressed: () => showTopToast(context, 'Gone', onUndo: () {}),
                child: const Text('undo')),
          ]),
        ),
      ),
    ));
    await tester.tap(find.text('err'));
    await tester.pump(); // first frame starts the slide-in
    await tester.pump(const Duration(milliseconds: 400));
    final live = find.semantics.byFlag(SemanticsFlag.isLiveRegion);
    expect(live, findsOneWidget);
    expect(live.evaluate().single.label, contains('Boom'));
    // 5s on, a plain toast would be gone; an error is still up.
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Boom'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Boom'), findsNothing);

    await tester.tap(find.text('undo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final size = tester.getSize(find.byType(Tappable));
    expect(size.height, greaterThanOrEqualTo(48));
    expect(size.width, greaterThanOrEqualTo(48));
    tester.semantics.tap(find.semantics.byLabel('Undo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Gone'), findsNothing);
    handle.dispose();
  });

  testWidgets('an undo toast stays up longer than a plain one', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showTopToast(context, 'Deleted', onUndo: () {}),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Undo'), findsOneWidget);
    // Still there at 4s, where a plain toast would already be gone.
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Deleted'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('a failed undo says so in an error toast', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showTopToast(context, 'Deleted',
                onUndo: () async => throw Exception("Couldn't restore 1 of 1")),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pump(); // first frame starts the slide-in
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Undo'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("Couldn't restore 1 of 1"), findsOneWidget);
    expect(find.text('Deleted'), findsNothing);
    await tester.pump(const Duration(seconds: 9));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text("Couldn't restore 1 of 1"), findsNothing);
  });
}
