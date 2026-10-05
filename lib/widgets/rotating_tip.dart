import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/insights.dart';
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

/// Home's insight card: rotates the ranked insights when there are any, and
/// generic tips otherwise. A new one every [interval], the old one drifting
/// up and out as the next rises in, the bulb popping on each change.
///
/// Holds still when the tab is hidden (a [Timer] ignores [TickerMode]) and
/// under reduced motion or a screen reader: WCAG 2.2.2 wants auto-updating
/// content to be pausable, and a screen reader user gets a "Next tip" action.
class RotatingTip extends StatefulWidget {
  const RotatingTip(
      {super.key, this.insights = const [], required this.onOpen});

  static const interval = Duration(seconds: 7);

  /// Ranked insights to rotate through; empty falls back to [kTips].
  final List<Insight> insights;

  /// Called with the route to open: the insight's, or `/analytics` for a tip.
  final ValueChanged<String> onOpen;

  @override
  State<RotatingTip> createState() => _RotatingTipState();
}

class _RotatingTipState extends State<RotatingTip> {
  final _random = Random();
  late int _index = widget.insights.isEmpty ? _random.nextInt(kTips.length) : 0;
  late final Timer _timer = Timer.periodic(RotatingTip.interval, (_) {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return;
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      return;
    }
    _next();
  });

  int get _count =>
      widget.insights.isEmpty ? kTips.length : widget.insights.length;

  @override
  void initState() {
    super.initState();
    _timer; // late final: starts the clock.
  }

  @override
  void didUpdateWidget(RotatingTip old) {
    super.didUpdateWidget(old);
    // Switching between tips and insights restarts the order; a shorter list
    // (a row deleted) must not leave the index past its end.
    if (old.insights.isEmpty != widget.insights.isEmpty) {
      _index = widget.insights.isEmpty ? _random.nextInt(kTips.length) : 0;
    } else if (_index >= _count) {
      _index = 0;
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  /// Insights go in rank order; tips go to any tip but the current one.
  void _next() {
    if (_count < 2) return;
    setState(() => _index = widget.insights.isEmpty
        ? (_index + 1 + _random.nextInt(_count - 1)) % _count
        : (_index + 1) % _count);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final duration = AppMotion.of(context, AppMotion.smooth);
    final insight = widget.insights.isEmpty ? null : widget.insights[_index];
    final message = insight?.message ?? kTips[_index];
    final tone = switch (insight?.tone) {
      InsightTone.good => colors.income,
      InsightTone.watch => colors.gold,
      _ => colors.lavender,
    };
    final key = ValueKey('$_index$message');
    return Tappable(
      label: insight == null
          ? '$message Open analytics'
          : '${insight.title}. ${insight.message}',
      radius: AppRadius.md,
      onTap: () => widget.onOpen(insight?.route ?? '/analytics'),
      customActions: _count < 2
          ? null
          : {
              CustomSemanticsAction(
                  label: insight == null ? 'Next tip' : 'Next insight'): _next
            },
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
              key: key,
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
                  color: tone.withValues(alpha: colors.isDark ? 0.22 : 0.10),
                ),
                child: Icon(insight?.icon ?? Symbols.lightbulb_rounded,
                    size: 18, color: tone),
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
                    final incoming = child.key == key;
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
                  child: Column(
                    key: key,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (insight != null)
                        Text(insight.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodySmall.copyWith(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary)),
                      Text(
                        message,
                        maxLines: insight == null ? 4 : 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall.copyWith(
                            fontSize: 12.5,
                            height: 1.35,
                            color: insight == null
                                ? colors.textPrimary
                                : colors.textSecondary),
                      ),
                    ],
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
