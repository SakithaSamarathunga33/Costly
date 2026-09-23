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
  });

  final TextEditingController controller;
  final String currencySymbol;
  final MoneyType type;
  final bool autofocus;
  final ValueChanged<String>? onChanged;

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
        return Semantics(
          label: 'Amount ${widget.currencySymbol} $whole$cents',
          excludeSemantics: true,
          child: ScaleTransition(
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
                        style: g(18, FontWeight.w500, colors.textSecondary)),
                    const SizedBox(width: 8),
                    Text(
                      whole,
                      style: g(
                        58,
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
                      height: 46,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: colors.lavender,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Text(cents,
                        style: g(26, FontWeight.w500, colors.textSecondary)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 3×4 keypad (1–9, ., 0, backspace) that edits [controller]. Keys are 50dp
/// tall with no chrome — the grid reads as keys because of the spacing, not
/// because every key is boxed.
class AmountKeypad extends StatelessWidget {
  const AmountKeypad({
    super.key,
    required this.controller,
    this.onChanged,
    this.maxDigits = 9,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final int maxDigits;

  void _set(String v) {
    controller.text = v;
    onChanged?.call(v);
  }

  void _press(String key) {
    HapticFeedback.selectionClick();
    final t = controller.text;
    if (key == 'back') {
      if (t.isNotEmpty) _set(t.substring(0, t.length - 1));
    } else if (key == '.') {
      if (!t.contains('.')) _set(t.isEmpty ? '0.' : '$t.');
    } else {
      final digits = t.replaceAll('.', '');
      if (digits.length >= maxDigits) return;
      final dot = t.indexOf('.');
      if (dot != -1 && t.length - dot > 2) return; // two decimals max
      _set(t == '0' ? key : '$t$key');
    }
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
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
      childAspectRatio: 2.3,
      children: [
        for (final k in keys)
          Semantics(
            button: true,
            label: k == 'back' ? 'Delete last digit' : k,
            excludeSemantics: true,
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _press(k),
                onLongPress: k == 'back' ? () => _set('') : null,
                child: Center(
                  child: k == 'back'
                      ? Icon(Symbols.backspace_rounded,
                          size: 26, color: colors.textSecondary)
                      : Text(
                          k,
                          style: TextStyle(
                            fontFamily: AppTypography.headingFamily,
                            fontSize: 26,
                            fontWeight: FontWeight.w500,
                            color: colors.textPrimary,
                          ),
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
