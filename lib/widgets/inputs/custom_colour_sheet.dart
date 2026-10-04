import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../feedback/app_button.dart';
import '../layout/app_bottom_sheet.dart';
import '../money/category_icon.dart';

/// Any colour, picked on a saturation/brightness box and a hue bar. Returns
/// the ARGB value on Use colour, null when dismissed. The swatch keeps the
/// exact pick; glyphs stay readable because `categoryTone` adjusts them.
Future<int?> showCustomColourSheet(
  BuildContext context, {
  required int initial,
  required IconData icon,
}) {
  // HSV, not Color: dragging to grey keeps the hue instead of resetting it.
  final picked = ValueNotifier(HSVColor.fromColor(Color(initial)));
  return showAppBottomSheet<int>(
    context,
    title: 'Custom colour',
    action: Builder(
      builder: (ctx) => AppButton(
        label: 'Use colour',
        onPressed: () =>
            Navigator.of(ctx).pop(picked.value.toColor().toARGB32()),
      ),
    ),
    child: ValueListenableBuilder<HSVColor>(
      valueListenable: picked,
      builder: (context, hsv, _) {
        final colors = context.colors;
        final colour = hsv.toColor();
        final hex = (colour.toARGB32() & 0xFFFFFF)
            .toRadixString(16)
            .padLeft(6, '0')
            .toUpperCase();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colour,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.border),
                ),
              ),
              const SizedBox(width: 12),
              CategoryIcon(icon: icon, color: colour, size: 52),
              const SizedBox(width: 12),
              Text('#$hex',
                  style: AppTypography.titleMedium.copyWith(
                      color: colors.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
            const SizedBox(height: AppSpacing.lg),
            _ShadeBox(picked: picked),
            const SizedBox(height: AppSpacing.sm),
            _HueBar(picked: picked),
            const SizedBox(height: AppSpacing.sm),
          ],
        );
      },
    ),
  );
}

/// Claims the pointer on contact, so a drag here never moves the sheet, and
/// reports every position along the way.
Widget _track(void Function(Offset local) onPoint, Widget child) =>
    RawGestureDetector(
      gestures: {
        EagerGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                EagerGestureRecognizer.new, (_) {}),
      },
      child: Listener(
        onPointerDown: (e) => onPoint(e.localPosition),
        onPointerMove: (e) => onPoint(e.localPosition),
        child: child,
      ),
    );

/// Arrow keys for the two controls, plus a focus ring.
Widget _keys(Map<LogicalKeyboardKey, VoidCallback> keys, Widget child) => Focus(
      onKeyEvent: (_, e) {
        final run = e is KeyUpEvent ? null : keys[e.logicalKey];
        run?.call();
        return run == null ? KeyEventResult.ignored : KeyEventResult.handled;
      },
      child: Builder(
        builder: (context) => DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Focus.of(context).hasFocus
                ? Border.all(color: context.colors.ring, width: 2)
                : null,
          ),
          child: child,
        ),
      ),
    );

Widget _knob(double size, Color fill) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 4)],
      ),
    );

/// Left to right adds colour, top to bottom darkens.
class _ShadeBox extends StatelessWidget {
  const _ShadeBox({required this.picked});

  final ValueNotifier<HSVColor> picked;
  static const _height = 190.0;

  static String _say(double s, double v) =>
      '${(s * 100).round()}% colour, ${(v * 100).round()}% brightness';

  void _nudge(double ds, double dv) {
    final v = picked.value;
    picked.value = v
        .withSaturation((v.saturation + ds).clamp(0.0, 1.0))
        .withValue((v.value + dv).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final hsv = picked.value;
    final pure = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    final radius = BorderRadius.circular(AppRadius.lg);
    return Semantics(
      slider: true,
      label: 'Shade',
      value: _say(hsv.saturation, hsv.value),
      increasedValue: _say(hsv.saturation, (hsv.value + 0.05).clamp(0.0, 1.0)),
      decreasedValue: _say(hsv.saturation, (hsv.value - 0.05).clamp(0.0, 1.0)),
      onIncrease: () => _nudge(0, 0.05),
      onDecrease: () => _nudge(0, -0.05),
      child: _keys({
        LogicalKeyboardKey.arrowLeft: () => _nudge(-0.04, 0),
        LogicalKeyboardKey.arrowRight: () => _nudge(0.04, 0),
        LogicalKeyboardKey.arrowUp: () => _nudge(0, 0.04),
        LogicalKeyboardKey.arrowDown: () => _nudge(0, -0.04),
      }, LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        return _track(
          (p) => picked.value = picked.value
              .withSaturation((p.dx / w).clamp(0.0, 1.0))
              .withValue(1 - (p.dy / _height).clamp(0.0, 1.0)),
          SizedBox(
            key: const ValueKey('shade-box'),
            height: _height,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    gradient: LinearGradient(colors: [Colors.white, pure]),
                  ),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xFF000000)],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: hsv.saturation * w - 14,
                top: (1 - hsv.value) * _height - 14,
                child: _knob(28, hsv.toColor()),
              ),
            ]),
          ),
        );
      })),
    );
  }
}

/// A thumb-sized rainbow: 28px track, 32px handle, 48px touch strip.
class _HueBar extends StatelessWidget {
  const _HueBar({required this.picked});

  final ValueNotifier<HSVColor> picked;

  void _turn(double d) {
    final v = picked.value;
    picked.value = v.withHue((v.hue + d) % 360);
  }

  @override
  Widget build(BuildContext context) {
    final hue = picked.value.hue;
    return Semantics(
      slider: true,
      label: 'Hue',
      value: '${hue.round()} degrees',
      increasedValue: '${((hue + 10) % 360).round()} degrees',
      decreasedValue: '${((hue - 10) % 360).round()} degrees',
      onIncrease: () => _turn(10),
      onDecrease: () => _turn(-10),
      child: _keys({
        LogicalKeyboardKey.arrowLeft: () => _turn(-5),
        LogicalKeyboardKey.arrowDown: () => _turn(-5),
        LogicalKeyboardKey.arrowRight: () => _turn(5),
        LogicalKeyboardKey.arrowUp: () => _turn(5),
      }, LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        return _track(
          (p) => picked.value =
              picked.value.withHue((p.dx / w).clamp(0.0, 1.0) * 359.9),
          SizedBox(
            key: const ValueKey('hue-bar'),
            height: 48,
            child: Stack(
              alignment: Alignment.centerLeft,
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: 28,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(colors: [
                      Color(0xFFFF0000),
                      Color(0xFFFFFF00),
                      Color(0xFF00FF00),
                      Color(0xFF00FFFF),
                      Color(0xFF0000FF),
                      Color(0xFFFF00FF),
                      Color(0xFFFF0000),
                    ]),
                  ),
                ),
                Positioned(
                  left: hue / 360 * w - 16,
                  child: _knob(32, HSVColor.fromAHSV(1, hue, 1, 1).toColor()),
                ),
              ],
            ),
          ),
        );
      })),
    );
  }
}
