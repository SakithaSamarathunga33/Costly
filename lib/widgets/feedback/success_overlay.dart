import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../app_animations.dart';
import '../money/money_text.dart';

/// The end of the add sheet: the page behind blurs and the saved amount is
/// carried out of the summary pill ([carryFrom], Family's shared amount) to
/// the middle of the screen, signed and in its money colour. A purple badge
/// grows in and its check draws with a success haptic; the words and the
/// [leading] + [caption] pill (the same shape as the summary pill) rise in
/// after it (Fold's payment check). It closes itself after 1.4s (4s with a
/// screen reader), or sooner on Back or a tap, never before [_minShown]:
/// [beforeExit] runs first, once, so a caller takes its sheet away under the
/// overlay (the sheet never shows again behind it), then the overlay sinks
/// back into the page it reveals (Family settling into Home).
Future<void> showSuccessOverlay(
  BuildContext context, {
  required String message,
  required double amount,
  required String currencySymbol,
  MoneyType type = MoneyType.neutral,
  String? caption,
  Widget? leading,
  Rect? carryFrom,
  VoidCallback? beforeExit,
}) async {
  unawaited(HapticFeedback.mediumImpact());
  final navigator = Navigator.of(context, rootNavigator: true);
  final asked = Completer<void>();
  void close() {
    if (!asked.isCompleted) asked.complete();
  }

  // Holding the route means the dismissal removes *this* overlay, never
  // whatever happens to be on top after 1.4s.
  final route = PageRouteBuilder<void>(
    opaque: false,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: AppMotion.fast,
    reverseTransitionDuration: AppMotion.normal,
    // Back asks to close rather than popping: a bare pop left the sheet
    // showing with a busy Save, and a second back then lost the saved
    // result. Closing always goes through [beforeExit].
    pageBuilder: (_, __, ___) => PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: _SuccessOverlay(
        onClose: close,
        message: message,
        amount: amount,
        currencySymbol: currencySymbol,
        type: type,
        caption: caption,
        leading: leading,
        carryFrom: carryFrom,
      ),
    ),
    transitionsBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
  );
  // A screen reader needs time to read it out.
  final dwell = MediaQuery.accessibleNavigationOf(context)
      ? const Duration(seconds: 4)
      : const Duration(milliseconds: 1400);
  final timeUp = Completer<void>();
  final timer = Timer(dwell, timeUp.complete);
  final shown = navigator.push(route);
  // An early close waits out [_minShown], so the second tap of a double tap
  // on Save never closes it unseen.
  await Future.any([
    timeUp.future,
    Future.wait([asked.future, Future<void>.delayed(_minShown)]),
  ]);
  timer.cancel();
  try {
    beforeExit?.call();
  } finally {
    // Never left blocking the app, whatever the caller did.
    if (route.isCurrent) {
      navigator.pop();
    } else if (route.isActive) {
      navigator.removeRoute(route);
    }
  }
  await shown;
}

/// How long the overlay stays up at least, however soon it is asked to close.
const _minShown = Duration(milliseconds: 500);

class _SuccessOverlay extends StatefulWidget {
  const _SuccessOverlay({
    required this.onClose,
    required this.message,
    required this.amount,
    required this.currencySymbol,
    required this.type,
    this.caption,
    this.leading,
    this.carryFrom,
  });

  final VoidCallback onClose;
  final String message;
  final double amount;
  final String currencySymbol;
  final MoneyType type;
  final String? caption;
  final Widget? leading;
  final Rect? carryFrom;

  @override
  State<_SuccessOverlay> createState() => _SuccessOverlayState();
}

class _SuccessOverlayState extends State<_SuccessOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: AppMotion.premium,
  )..forward();
  final _amountKey = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _ctrl.value = 1;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// The [i]th line under the badge: in once the check starts to draw
  /// (just under half of [AppMotion.premium]), each a beat after the one
  /// above.
  static Widget _follow(int i, Widget child) => FadeSlideIn(
        delay: Duration(milliseconds: 220 + 40 * i),
        duration: AppMotion.normal,
        beginSlideY: 0.35,
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final route = ModalRoute.of(context)?.animation;

    // One stable label: the words come in a beat late, and a live region
    // whose merged label grew would be read out again.
    return Semantics(
      liveRegion: true,
      excludeSemantics: true,
      onTap: widget.onClose,
      onTapHint: 'close',
      label: [
        widget.message,
        MoneyText.spoken(
            MoneyType.neutral, widget.amount, widget.currencySymbol),
        if (widget.caption != null) widget.caption!.replaceAll(' · ', ', '),
      ].join(', '),
      // A tap anywhere closes it; the Semantics above carries the action.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onClose,
        // A route of its own with no Material under it: without this the
        // text falls back to the yellow-underlined error style.
        child: Material(
          type: MaterialType.transparency,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: ColoredBox(
              color: colors.background.withValues(alpha: 0.72),
              // Scrolls only when it cannot fit (2x text in landscape).
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Align(
                      alignment: const Alignment(0, -0.15),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: _sinkOnExit(route, reduced, _content(colors)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The badge, the amount, the words and what was saved, top to bottom.
  Widget _content(AppColors colors) {
    final figure = FittedBox(
      fit: BoxFit.scaleDown,
      child: MoneyText(
        key: _amountKey,
        amount: widget.amount,
        type: widget.type,
        size: MoneySize.display,
        currencySymbol: widget.currencySymbol,
      ),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 96,
            height: 96,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) => CustomPaint(
                painter: _BadgeCheckPainter(
                  progress: _ctrl.value,
                  fill: colors.primary,
                  check: colors.onPrimary,
                  glow: colors.primary.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Carried out of the summary pill; without one it rises in with
          // the words.
          widget.carryFrom == null
              ? _follow(0, figure)
              : CarryFrom(
                  from: widget.carryFrom,
                  anchor: _amountKey,
                  child: figure,
                ),
          const SizedBox(height: 8),
          _follow(
            1,
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style:
                  AppTypography.bodyLarge.copyWith(color: colors.textPrimary),
            ),
          ),
          if (widget.caption != null) ...[
            const SizedBox(height: 24),
            _follow(2, _detailPill(colors)),
          ],
        ],
      ),
    );
  }

  /// Leaving, the content sinks a little as the route fades it, into the
  /// page underneath; the blur and scrim only fade. Still under reduced
  /// motion.
  static Widget _sinkOnExit(
      Animation<double>? route, bool reduced, Widget child) {
    if (route == null || reduced) return child;
    return DualTransitionBuilder(
      animation: route,
      forwardBuilder: (_, __, child) => child!,
      // [a] runs 0 → 1 as the route leaves.
      reverseBuilder: (_, a, child) => ScaleTransition(
        scale: Tween<double>(begin: 1, end: 0.96)
            .animate(CurvedAnimation(parent: a, curve: AppMotion.standard)),
        child: child,
      ),
      child: child,
    );
  }

  /// What was saved, where and when, in the summary pill's shape.
  Widget _detailPill(AppColors colors) => Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: EdgeInsets.fromLTRB(widget.leading == null ? 16 : 8, 8, 16, 8),
        decoration: BoxDecoration(
          color: colors.surfaceVariant,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.leading != null) ...[
              widget.leading!,
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                widget.caption!,
                style: AppTypography.labelLarge
                    .copyWith(color: colors.textPrimary),
              ),
            ),
          ],
        ),
      );
}

/// A purple disc grows in over the first 40%, then a check strokes across
/// it; a soft glow sits behind.
class _BadgeCheckPainter extends CustomPainter {
  _BadgeCheckPainter({
    required this.progress,
    required this.fill,
    required this.check,
    required this.glow,
  });

  final double progress;
  final Color fill;
  final Color check;
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 16;
    final growT = AppMotion.entrance.transform(
      (progress / 0.4).clamp(0.0, 1.0),
    );

    canvas.drawCircle(
      center,
      radius + 16,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glow.withValues(alpha: glow.a * growT),
            glow.withValues(alpha: 0),
          ],
          stops: const [0.55, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius + 16)),
    );

    // Never from nothing: the disc starts at 60% and fades up as it grows.
    canvas.drawCircle(
      center,
      radius * (0.6 + 0.4 * growT),
      Paint()..color = fill.withValues(alpha: fill.a * growT),
    );

    final checkT = ((progress - 0.4) / 0.6).clamp(0.0, 1.0);
    if (checkT <= 0) return;
    final s = radius / 32;
    final path = Path()
      ..moveTo(center.dx - 12 * s, center.dy + 1 * s)
      ..lineTo(center.dx - 3.5 * s, center.dy + 9.5 * s)
      ..lineTo(center.dx + 13 * s, center.dy - 8 * s);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = check;
    for (final m in path.computeMetrics()) {
      canvas.drawPath(
        m.extractPath(0, m.length * AppMotion.standard.transform(checkT)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BadgeCheckPainter old) =>
      old.progress != progress ||
      old.fill != fill ||
      old.check != check ||
      old.glow != glow;
}
