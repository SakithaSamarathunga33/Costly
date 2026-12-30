import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../money/money_text.dart';

/// The amount being typed: currency code, a 58pt Geist figure, a static
/// caret and the decimals at 26pt. No card behind it — the number is the hero.
///
/// The digit just typed rises into place (Wise / Five Cents' ticker), decimals
/// not typed yet stay dim, and [shake] shakes the figure sideways when a key
/// is refused or the amount is missing (Wise's over-limit wiggle).
class AmountInput extends StatefulWidget {
  const AmountInput({
    super.key,
    required this.controller,
    required this.currencySymbol,
    this.type = MoneyType.expense,
    this.autofocus = false,
    this.onChanged,
    this.onSubmit,
    this.focusNode,
    this.errorText,
    this.boxed = false,
    this.shake,
    this.figureKey,
  });

  /// Marks the figure itself (currency and digits, without padding or the
  /// error line), so the add sheet can carry it to and from its summary pill.
  final GlobalKey? figureKey;

  /// Shakes the figure each time it notifies (a refused key, no amount).
  final Listenable? shake;

  /// The add sheet's look: the figure left-aligned on a tinted card with the
  /// currency in a pill beside it.
  final bool boxed;

  final TextEditingController controller;
  final String currencySymbol;
  final MoneyType type;
  final bool autofocus;
  final ValueChanged<String>? onChanged;

  /// Enter on a hardware keyboard (web / desktop).
  final VoidCallback? onSubmit;

  /// Lets the form move focus here when the amount is invalid.
  final FocusNode? focusNode;

  /// Inline validation message, shown under the figure with an icon.
  final String? errorText;

  /// "1850.5" -> "1,850" + ".50"; "" -> "0" + ".00".
  static (String, String) split(String raw) {
    if (raw.isEmpty) return ('0', '.00');
    final parts = raw.split('.');
    final whole = parts.first.isEmpty
        ? '0'
        : NumberFormat('#,##0').format(int.tryParse(parts.first) ?? 0);
    if (parts.length == 1) return (whole, '.00');
    return (whole, '.${parts[1].padRight(2, '0')}');
  }

  /// Kept for callers that only need the flat display string.
  static String display(String raw) {
    final (whole, cents) = split(raw);
    return cents == '.00' && !raw.contains('.') ? whole : '$whole$cents';
  }

  @override
  State<AmountInput> createState() => _AmountInputState();
}

class _AmountInputState extends State<AmountInput>
    with TickerProviderStateMixin {
  late final AnimationController _roll =
      AnimationController(vsync: this, duration: AppMotion.fast, value: 1);
  late final AnimationController _shake =
      AnimationController(vsync: this, duration: AppMotion.normal);
  String _last = '';

  /// The text whose last digit is rising; any other text shows still.
  String? _rolling;
  bool _focused = false;

  /// Digits, point and backspace from a hardware keyboard, so the figure can
  /// be typed on web and desktop where there is no touch keypad in reach.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final k = event.logicalKey;
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      if (widget.onSubmit == null) return KeyEventResult.ignored;
      widget.onSubmit!();
      return KeyEventResult.handled;
    }
    final key = AmountKeypad.keyFor(k);
    if (key == null) return KeyEventResult.ignored;
    final refused = AmountKeypad.apply(widget.controller, key);
    if (refused != null) {
      _shakeNow();
      AmountKeypad.announce(context, refused);
    }
    widget.onChanged?.call(widget.controller.text);
    return KeyEventResult.handled;
  }

  @override
  void initState() {
    super.initState();
    _last = widget.controller.text;
    widget.controller.addListener(_onEdit);
    widget.shake?.addListener(_shakeNow);
  }

  @override
  void didUpdateWidget(covariant AmountInput old) {
    super.didUpdateWidget(old);
    if (old.shake != widget.shake) {
      old.shake?.removeListener(_shakeNow);
      widget.shake?.addListener(_shakeNow);
    }
  }

  void _shakeNow() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    _shake.forward(from: 0);
  }

  void _onEdit() {
    final text = widget.controller.text;
    if (text == _last) return;
    // A digit typed on the end, or over the lone starting "0".
    final grew = RegExp(r'\d$').hasMatch(text) &&
        ((text.length == _last.length + 1 && text.startsWith(_last)) ||
            (_last == '0' && text.length == 1));
    _last = text;
    if (!mounted) return;
    // Only a digit added rolls; a delete or the point just shows.
    if (grew && !MediaQuery.disableAnimationsOf(context)) {
      _rolling = text;
      _roll.forward(from: 0);
    } else {
      _rolling = null;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onEdit);
    widget.shake?.removeListener(_shakeNow);
    _roll.dispose();
    _shake.dispose();
    super.dispose();
  }

  /// A sideways shake that dies out: three swings over 250ms.
  Widget _shaking(Widget child) => AnimatedBuilder(
        animation: _shake,
        child: child,
        builder: (context, child) {
          final t = _shake.value;
          final dx = _shake.isAnimating
              ? math.sin(t * math.pi * 6) * 8 * (1 - t)
              : 0.0;
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
      );

  Widget _boxed(BuildContext context, Row digits) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      decoration: BoxDecoration(
        color: colors.isDark ? colors.background : colors.surfaceVariant,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(color: colors.border),
            ),
            child: Text(widget.currencySymbol,
                style: AppTypography.labelLarge
                    .copyWith(color: colors.textPrimary)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: digits,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final empty = widget.controller.text.isEmpty;

    TextStyle g(double size, FontWeight weight, Color color) => TextStyle(
          fontFamily: AppTypography.headingFamily,
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: 1,
          letterSpacing: size * -0.04,
          fontFeatures: AppTypography.tabular,
        );

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final raw = widget.controller.text;
        final (whole, cents) = AmountInput.split(raw);
        // Decimals typed so far vs the zeros still to come, which stay dim:
        // "12.5" shows ".5" then a faint "0".
        final dot = raw.indexOf('.');
        final typedCents = dot == -1 ? '' : raw.substring(dot);
        final padCents = cents.substring(typedCents.length);
        // Where the digit just typed sits: the last decimal or the last
        // whole digit.
        final rolling = _rolling == raw;
        final rollWhole = rolling && dot == -1 ? whole.length - 1 : null;
        final rollCents = rolling && dot != -1 ? typedCents.length - 1 : null;
        // 3:1 on either sheet, as large text needs.
        final faint =
            colors.textPrimary.withValues(alpha: colors.isDark ? 0.35 : 0.5);
        final kind = switch (widget.type) {
          MoneyType.income => 'Income ',
          MoneyType.expense => 'Expense ',
          MoneyType.transfer => 'Transfer ',
          MoneyType.neutral => '',
        };
        // Integer, caret, decimals; the caller adds the currency.
        Row digits(double big, double caret, double small) => Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                _RollingText(
                  [
                    (
                      whole,
                      g(big, FontWeight.w600,
                          empty ? faint : colors.textPrimary)
                    )
                  ],
                  roll: _roll,
                  rollAt: rollWhole,
                ),
                const SizedBox(width: 4),
                // Caret sits between the integer and the decimals, exactly
                // where the next digit lands. It does not blink: a looping
                // ticker for a painted bar costs frames all the time and
                // buys nothing over the keypad's own feedback.
                Container(
                  width: 3,
                  height: caret,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: colors.lavender,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                _RollingText(
                  [
                    (
                      typedCents,
                      g(small, FontWeight.w500, colors.textSecondary)
                    ),
                    (padCents, g(small, FontWeight.w500, faint)),
                  ],
                  roll: _roll,
                  rollAt: rollCents,
                ),
              ],
            );
        // Live so each key press is read back as the figure changes.
        final figure = Semantics(
          label: '${kind}amount',
          value: '${widget.currencySymbol} $whole$cents',
          liveRegion: true,
          focusable: true,
          excludeSemantics: true,
          child: Focus(
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
            onKeyEvent: _onKey,
            onFocusChange: (f) => setState(() => _focused = f),
            child: Builder(
              builder: (focusContext) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Focus.of(focusContext).requestFocus(),
                child: _shaking(DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                        widget.boxed ? AppRadius.lg : AppRadius.md),
                    border: _focused
                        ? Border.all(color: colors.ring, width: 2)
                        : null,
                  ),
                  child: widget.boxed
                      ? _boxed(context, digits(54, 40, 24))
                      : Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              key: widget.figureKey,
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(widget.currencySymbol,
                                    style: g(18, FontWeight.w500,
                                        colors.textSecondary)),
                                const SizedBox(width: 8),
                                ...digits(58, 46, 26).children,
                              ],
                            ),
                          ),
                        ),
                )),
              ),
            ),
          ),
        );
        final error = widget.errorText;
        if (error == null) return figure;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            figure,
            // Icon + words, so the error is never colour alone.
            Semantics(
              liveRegion: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Symbols.error_rounded, size: 16, color: colors.danger),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(error,
                        style: AppTypography.bodySmall
                            .copyWith(color: colors.danger)),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// [parts] in their styles, with the character at [rollAt] rising into its
/// place while [roll] runs. One Text keeps the figure whole (layout, finders,
/// semantics); a copy of the character slides up over its transparent slot.
class _RollingText extends StatelessWidget {
  const _RollingText(this.parts, {required this.roll, this.rollAt});

  final List<(String, TextStyle)> parts;
  final Animation<double> roll;
  final int? rollAt;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: roll,
        builder: (context, _) {
          final at = roll.isAnimating ? rollAt : null;
          final spans = <TextSpan>[];
          (String, TextStyle)? rolled;
          var start = 0;
          for (final (text, style) in parts) {
            final i = at == null ? -1 : at - start;
            if (i >= 0 && i < text.length) {
              rolled = (text[i], style);
              spans.addAll([
                TextSpan(text: text.substring(0, i), style: style),
                TextSpan(
                    text: text[i],
                    style: style.copyWith(color: Colors.transparent)),
                TextSpan(text: text.substring(i + 1), style: style),
              ]);
            } else {
              spans.add(TextSpan(text: text, style: style));
            }
            start += text.length;
          }
          final line = Text.rich(TextSpan(children: spans));
          if (rolled == null) return line;
          final painter = TextPainter(
            text: TextSpan(children: spans),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final x = painter
              .getOffsetForCaret(TextPosition(offset: at!), Rect.zero)
              .dx;
          final rise = painter.height * 0.4;
          painter.dispose();
          final t = AppMotion.standard.transform(roll.value);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              line,
              Positioned(
                left: x,
                top: 0,
                child: Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, (1 - t) * rise),
                    // Rich like the line, so system bold text treats both alike.
                    child:
                        Text.rich(TextSpan(text: rolled.$1, style: rolled.$2)),
                  ),
                ),
              ),
            ],
          );
        },
      );
}

/// 3×4 number pad (1–9, ., 0, backspace) that edits [controller]: big digits
/// straight on the sheet, no boxes. A key answers the moment a finger lands
/// (a soft disc behind it and a slight press-in, Five Cents' keypad); a key a
/// limit refuses buzzes, calls [onRejected] and says why to a screen reader.
class AmountKeypad extends StatelessWidget {
  const AmountKeypad({
    super.key,
    required this.controller,
    this.onChanged,
    this.onRejected,
    this.maxDigits = 9,
    this.keyHeight = 50,
    this.rowGap = 8,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;

  /// A key was refused (too many digits or decimals, a second point), with
  /// why. The caller shows the reason; without one it is announced here.
  final ValueChanged<String>? onRejected;
  final int maxDigits;

  /// Height of each key row; keep it at least 48 (the touch target).
  final double keyHeight;

  /// Space between rows; the add sheet closes it on short screens rather
  /// than shrink the keys.
  final double rowGap;

  void _clear() {
    if (controller.text.isEmpty) return;
    HapticFeedback.mediumImpact();
    controller.text = '';
    onChanged?.call('');
  }

  /// Applies a keypad key ('0'-'9', '.', 'back') to [controller]. Returns
  /// why a limit refused it, or null when it was taken.
  static String? apply(TextEditingController controller, String key,
      {int maxDigits = 9}) {
    final t = controller.text;
    if (key == 'back') {
      if (t.isNotEmpty) controller.text = t.substring(0, t.length - 1);
    } else if (key == '.') {
      if (t.contains('.')) return 'The amount already has a decimal point';
      controller.text = t.isEmpty ? '0.' : '$t.';
    } else {
      final digits = t.replaceAll('.', '');
      if (digits.length >= maxDigits) return 'Up to $maxDigits digits';
      final dot = t.indexOf('.');
      if (dot != -1 && t.length - dot > 2) return 'Up to 2 decimals';
      controller.text = t == '0' ? key : '$t$key';
    }
    return null;
  }

  /// Reads a refusal out, since the figure itself did not change.
  static void announce(BuildContext context, String message) {
    SemanticsService.sendAnnouncement(
        View.of(context), message, Directionality.of(context));
  }

  /// The keypad key a hardware key stands for, or null.
  static String? keyFor(LogicalKeyboardKey k) {
    if (k == LogicalKeyboardKey.backspace || k == LogicalKeyboardKey.delete) {
      return 'back';
    }
    if (k == LogicalKeyboardKey.period ||
        k == LogicalKeyboardKey.numpadDecimal) {
      return '.';
    }
    final label = k.keyLabel;
    if (label.length == 1 && '0123456789'.contains(label)) return label;
    return null;
  }

  void _press(BuildContext context, String key) {
    final refused = apply(controller, key, maxDigits: maxDigits);
    if (refused == null) {
      HapticFeedback.selectionClick();
    } else {
      HapticFeedback.heavyImpact();
      if (onRejected != null) {
        onRejected!(refused);
      } else {
        announce(context, refused);
      }
    }
    onChanged?.call(controller.text);
  }

  @override
  Widget build(BuildContext context) {
    const keys = [
      '1', '2', '3', //
      '4', '5', '6', //
      '7', '8', '9', //
      '.', '0', 'back',
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < 4; r++) ...[
          if (r > 0) SizedBox(height: rowGap),
          SizedBox(
            height: keyHeight,
            child: Row(children: [
              for (var c = 0; c < 3; c++) ...[
                if (c > 0) const SizedBox(width: 8),
                Expanded(
                  child: _Key(
                    keys[r * 3 + c],
                    onTap: () => _press(context, keys[r * 3 + c]),
                    onLongPress: keys[r * 3 + c] == 'back' ? _clear : null,
                  ),
                ),
              ],
            ]),
          ),
        ],
      ],
    );
  }
}

/// One keypad key. The disc shows at once on touch-down (raw pointer events:
/// a tap that has to wait out the back key's long-press would never paint
/// it) and fades on release;
/// the glyph presses in to .9. Under reduced motion the disc still shows, the
/// glyph does not move. Keyboard focus shows the disc with a focus ring, like
/// every [Tappable].
class _Key extends StatefulWidget {
  const _Key(this.value, {required this.onTap, this.onLongPress});

  final String value;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool _down = false;
  bool _focused = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final k = widget.value;
    final still = MediaQuery.disableAnimationsOf(context);
    final release = AppMotion.of(context, AppMotion.fast);
    return Semantics(
      button: true,
      label: switch (k) {
        'back' => 'Delete last digit',
        '.' => 'decimal point',
        _ => k,
      },
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      excludeSemantics: true,
      child: Listener(
        onPointerDown: (_) => _press(true),
        onPointerUp: (_) => _press(false),
        onPointerCancel: (_) => _press(false),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.full),
            // The disc below is the press state; no ripple on top of it.
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            focusColor: Colors.transparent,
            // Keyboard focus only: a mouse click must not leave a ring.
            onFocusChange: (f) => setState(() => _focused = f &&
                FocusManager.instance.highlightMode ==
                    FocusHighlightMode.traditional),
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            child: Stack(
              alignment: Alignment.center,
              children: [
                LayoutBuilder(
                  builder: (context, c) => AnimatedOpacity(
                    opacity: _down || _focused ? 1 : 0,
                    duration: _down ? Duration.zero : release,
                    curve: AppMotion.standard,
                    child: Container(
                      width: c.maxHeight,
                      height: c.maxHeight,
                      decoration: BoxDecoration(
                        color: colors.surfaceVariant,
                        shape: BoxShape.circle,
                        border: _focused
                            ? Border.all(color: colors.ring, width: 2)
                            : null,
                      ),
                    ),
                  ),
                ),
                AnimatedScale(
                  scale: _down && !still ? 0.9 : 1,
                  duration: release,
                  curve: AppMotion.standard,
                  // Scales down rather than clipping at large text sizes.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: k == 'back'
                        ? Icon(Symbols.backspace_rounded,
                            size: 26, color: colors.textPrimary)
                        : Text(
                            k,
                            style: TextStyle(
                              fontFamily: AppTypography.headingFamily,
                              fontSize: 28,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
