import 'package:expense_tracker/widgets/app_animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _scaleOf(WidgetTester tester) => tester
    .widget<AnimatedScale>(find.descendant(
        of: find.byType(PressScale), matching: find.byType(AnimatedScale)))
    .scale;

Widget _app(Widget child, {bool still = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  group('PressScale', () {
    const box = PressScale(
        child: ColoredBox(
            color: Colors.black, child: SizedBox(width: 100, height: 50)));

    testWidgets('presses in while a finger is down and back on release',
        (tester) async {
      await tester.pumpWidget(_app(box));
      expect(_scaleOf(tester), 1);
      final g =
          await tester.startGesture(tester.getCenter(find.byType(PressScale)));
      await tester.pump();
      expect(_scaleOf(tester), 0.97);
      await g.up();
      await tester.pump();
      expect(_scaleOf(tester), 1);
    });

    testWidgets('lets go once the finger moves away (a scroll)',
        (tester) async {
      await tester.pumpWidget(_app(box));
      final g =
          await tester.startGesture(tester.getCenter(find.byType(PressScale)));
      await tester.pump();
      await g.moveBy(const Offset(0, 30));
      await tester.pump();
      expect(_scaleOf(tester), 1);
      await g.up();
    });

    testWidgets('stays still under reduced motion or when disabled',
        (tester) async {
      await tester.pumpWidget(_app(box, still: true));
      var g =
          await tester.startGesture(tester.getCenter(find.byType(PressScale)));
      await tester.pump();
      expect(_scaleOf(tester), 1);
      await g.up();

      await tester.pumpWidget(_app(const PressScale(
          enabled: false,
          child: ColoredBox(
              color: Colors.black, child: SizedBox(width: 100, height: 50)))));
      g = await tester.startGesture(tester.getCenter(find.byType(PressScale)));
      await tester.pump();
      expect(_scaleOf(tester), 1);
      await g.up();
    });
  });

  group('CarryFrom', () {
    Matrix4 matrix(WidgetTester tester) => tester
        .widget<Transform>(find.descendant(
            of: find.byType(CarryFrom), matching: find.byType(Transform)))
        .transform;

    Widget carried({Rect? from, bool still = false}) => _app(
          Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 200, top: 300),
              child: CarryFrom(
                from: from,
                child: const SizedBox(width: 40, height: 20),
              ),
            ),
          ),
          still: still,
        );

    testWidgets('starts where [from] was, at its size, and settles in place',
        (tester) async {
      const from = Rect.fromLTWH(10, 20, 120, 60);
      await tester.pumpWidget(carried(from: from));
      await tester.pump(); // measures, then starts
      await tester.pump();
      final start = MatrixUtils.transformRect(
          matrix(tester), const Rect.fromLTWH(0, 0, 40, 20));
      final origin = tester.getTopLeft(find.byType(CarryFrom));
      expect(start.left + origin.dx, closeTo(from.left, 1));
      expect(start.top + origin.dy, closeTo(from.top, 1));
      expect(start.height, closeTo(from.height, 1));

      await tester.pumpAndSettle();
      expect(matrix(tester), Matrix4.identity());
      expect(paintedRect(GlobalKey()), isNull);
    });

    testWidgets('does not move without [from] or under reduced motion',
        (tester) async {
      await tester.pumpWidget(carried());
      await tester.pump();
      expect(matrix(tester), Matrix4.identity());

      await tester.pumpWidget(Container());
      await tester.pumpWidget(
          carried(from: const Rect.fromLTWH(0, 0, 100, 100), still: true));
      await tester.pump();
      await tester.pump();
      expect(matrix(tester), Matrix4.identity());
    });

    testWidgets('under reduced motion it is never hidden, not even a frame',
        (tester) async {
      await tester.pumpWidget(
          carried(from: const Rect.fromLTWH(0, 0, 100, 100), still: true));
      expect(
          tester
              .widget<Opacity>(find.descendant(
                  of: find.byType(CarryFrom), matching: find.byType(Opacity)))
              .opacity,
          1);
    });
  });
}
