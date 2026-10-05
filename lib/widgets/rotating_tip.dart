import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'feedback/tappable.dart';

/// Short enough to sit in two or three lines beside the greeting.
const List<String> kTips = [
  'Small steps today, a wealthier tomorrow.',
  'Track every expense, even the small ones.',
  'Pay yourself first: save before you spend.',
  'Review your budget once a week.',
  'Little and often beats a lot, rarely.',
  'Set a budget per category to spot leaks.',
  'Make rent and bills recurring, then forget them.',
  'Tag trips and projects to see what they cost.',
  'Split shared bills so each part counts.',
  'Clear the costliest debt first.',
  'Wait a day before any unplanned buy.',
  'Give every savings goal a date.',
  'Check Trends for categories creeping up.',
  'Keep three months of costs as a cushion.',
  'Snap the receipt when you save the expense.',
];

/// Home's tip card: a new random tip every [interval], the old one drifting
/// up and out as the next rises in, the bulb popping on each change.
///
/// Holds still when the tab is hidden (a [Timer] ignores [TickerMode]) and
/// under reduced motion or a screen reader: WCAG 2.2.2 wants auto-updating
/// content to be pausable, and a screen reader user gets a "Next tip" action.
class RotatingTip extends StatefulWidget {
  const RotatingTip({super.key, required this.onTap});

  static const interval = Duration(seconds: 7);

  final VoidCallback onTap;

  @override
  State<RotatingTip> createState() => _RotatingTipState();
}

class _RotatingTipState extends State<RotatingTip> {
  final _random = Random();
  late int _index = _random.nextInt(kTips.length);
  late final Timer _timer = Timer.periodic(RotatingTip.interval, (_) {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return;
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      return;
    }
    _next();
  });

  @override
  void initState() {
    super.initState();
    _timer; // late final: starts the clock.
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  /// Any tip but the current one.
  void _next() => setState(() =>
      _index = (_index + 1 + _random.nextInt(kTips.length - 1)) % kTips.length);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final duration = AppMotion.of(context, AppMotion.smooth);
    final tip = kTips[_index];
    return Tappable(
      label: '$tip Open analytics',
      radius: AppRadius.md,
      onTap: widget.onTap,
      customActions: {const CustomSemanticsAction(label: 'Next tip'): _next},
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
        decoration: BoxDecoration(
          color: colors.primary.withValues(alpha: colors.isDark ? 0.14 : 0.07),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          children: [
            // Pop 1 → 1.15 → 1, replayed by the key on every change.
            TweenAnimationBuilder<double>(
              key: ValueKey(_index),
              tween: Tween(begin: 0, end: 1),
              duration: duration,
              curve: AppMotion.standard,
              builder: (_, t, child) =>
                  Transform.scale(scale: 1 + 0.15 * sin(pi * t), child: child),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.primary
                      .withValues(alpha: colors.isDark ? 0.22 : 0.10),
                ),
                child: Icon(Symbols.lightbulb_rounded,
                    size: 18, color: colors.lavender),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              // Tips differ in line count; the card eases to the new height.
              child: AnimatedSize(
                duration: duration,
                curve: AppMotion.standard,
                alignment: Alignment.centerLeft,
                child: AnimatedSwitcher(
                  duration: duration,
                  switchInCurve: AppMotion.standard,
                  switchOutCurve: Curves.easeIn,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...previous, if (current != null) current],
                  ),
                  // The new tip rises from below; the old one, playing its
                  // animation in reverse, leaves upward.
                  transitionBuilder: (child, anim) {
                    final incoming = child.key == ValueKey(_index);
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                                begin: Offset(0, incoming ? 0.25 : -0.25),
                                end: Offset.zero)
                            .animate(anim),
                        child: child,
                      ),
                    );
                  },
                  child: Text(
                    tip,
                    key: ValueKey(_index),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySmall.copyWith(
                        fontSize: 12.5,
                        height: 1.35,
                        color: colors.textPrimary),
                  ),
                ),
              ),
            ),
            Icon(Symbols.chevron_right_rounded,
                size: 18, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }
}
