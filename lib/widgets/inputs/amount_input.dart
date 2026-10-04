import 'package:flutter/material.dart';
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
/// Every keypress bumps the figure 1 → 1.04 → 1 so the tap registers visually
/// as well as haptically.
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
  });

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
    with SingleTickerProviderStateMixin {
  late final AnimationController _bump = AnimationController(
    vsync: this,
    duration: AppMotion.fast,
    lowerBound: 1.0,
    upperBound: 1.04,
  );
  String _last = '';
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
    AmountKeypad.apply(widget.controller, key);
    widget.onChanged?.call(widget.controller.text);
    return KeyEventResult.handled;
  }

  @override
  void initState() {
    super.initState();
    _last = widget.controller.text;
    widget.controller.addListener(_onEdit);
  }

  void _onEdit() {
    if (widget.controller.text == _last) return;
    _last = widget.controller.text;
    if (!mounted) return;
    if (!MediaQuery.disableAnimationsOf(context)) {
      _bump.forward().then((_) => _bump.reverse());
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onEdit);
    _bump.dispose();
    super.dispose();
  }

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
            child: ScaleTransition(
              scale: _bump,
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: digits,
              ),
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
        final (whole, cents) = AmountInput.split(widget.controller.text);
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
                Text(
                  whole,
                  style: g(
                    big,
                    FontWeight.w600,
                    empty
                        ? colors.textPrimary.withValues(alpha: 0.35)
                        : colors.textPrimary,
                  ),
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
                Text(cents,
                    style: g(small, FontWeight.w500, colors.textSecondary)),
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
                child: DecoratedBox(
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
                      : ScaleTransition(
                          scale: _bump,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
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
                        ),
                ),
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

/// 3×4 keypad (1–9, ., 0, backspace) that edits [controller]: raised r14
/// keys on the surface colour with a hairline border.
class AmountKeypad extends StatelessWidget {
  const AmountKeypad({
    super.key,
    required this.controller,
    this.onChanged,
    this.maxDigits = 9,
    this.keyHeight = 50,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final int maxDigits;

  /// Height of each key row; the add sheet shrinks it (never below 44) on
  /// short screens so all four rows stay visible.
  final double keyHeight;

  void _set(String v) {
    controller.text = v;
    onChanged?.call(v);
  }

  /// Applies a keypad key ('0'-'9', '.', 'back') to [controller].
  static void apply(TextEditingController controller, String key,
      {int maxDigits = 9}) {
    final t = controller.text;
    if (key == 'back') {
      if (t.isNotEmpty) controller.text = t.substring(0, t.length - 1);
    } else if (key == '.') {
      if (!t.contains('.')) controller.text = t.isEmpty ? '0.' : '$t.';
    } else {
      final digits = t.replaceAll('.', '');
      if (digits.length >= maxDigits) return;
      final dot = t.indexOf('.');
      if (dot != -1 && t.length - dot > 2) return; // two decimals max
      controller.text = t == '0' ? key : '$t$key';
    }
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

  void _press(String key) {
    HapticFeedback.selectionClick();
    apply(controller, key, maxDigits: maxDigits);
    onChanged?.call(controller.text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const keys = [
      '1', '2', '3', //
      '4', '5', '6', //
      '7', '8', '9', //
      '.', '0', 'back',
    ];
    Widget key(String k) => Expanded(
          child: Semantics(
            button: true,
            label: switch (k) {
              'back' => 'Delete last digit',
              '.' => 'decimal point',
              _ => k,
            },
            onTap: () => _press(k),
            onLongPress: k == 'back' ? () => _set('') : null,
            excludeSemantics: true,
            child: Material(
              color: colors.isDark ? colors.surfaceVariant : colors.surface,
              shadowColor: colors.primary.withValues(alpha: 0.25),
              elevation: colors.isDark ? 0 : 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: colors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _press(k),
                onLongPress: k == 'back' ? () => _set('') : null,
                // Scales down rather than clipping at large text sizes.
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: k == 'back'
                        ? Icon(Symbols.backspace_rounded,
                            size: 26, color: colors.textPrimary)
                        : Text(
                            k,
                            style: TextStyle(
                              fontFamily: AppTypography.headingFamily,
                              fontSize: 26,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < 4; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          SizedBox(
            height: keyHeight,
            child: Row(children: [
              for (var c = 0; c < 3; c++) ...[
                if (c > 0) const SizedBox(width: 8),
                key(keys[r * 3 + c]),
              ],
            ]),
          ),
        ],
      ],
    );
  }
}
