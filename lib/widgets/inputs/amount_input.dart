import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../money/money_text.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Amount display card from the design: tinted r24 card, "AMOUNT" caption,
/// currency + big figure. Driven by [controller]; edit it with [AmountKeypad].
class AmountInput extends StatelessWidget {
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

  /// "1850.5" -> "1,850.5"; "" -> "0.00".
  static String display(String raw) {
    if (raw.isEmpty) return '0.00';
    final parts = raw.split('.');
    final whole = parts.first.isEmpty ? '0' : NumberFormat('#,##0').format(int.tryParse(parts.first) ?? 0);
    return parts.length > 1 ? '$whole.${parts[1]}' : whole;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isIncome = type == MoneyType.income;
    final tint = isIncome ? colors.income : colors.expense;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Semantics(
        label: 'Amount ${display(controller.text)}',
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            color: isIncome ? colors.incomeTint : colors.expenseTint,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              Text('AMOUNT', style: AppTypography.labelSmall.copyWith(color: colors.textSecondary)),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(currencySymbol, style: AppTypography.labelLarge.copyWith(fontSize: 20, color: colors.textSecondary)),
                  const SizedBox(width: 4),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        display(controller.text),
                        style: AppTypography.headlineMoney.copyWith(
                          fontSize: 38,
                          letterSpacing: -1,
                          color: controller.text.isEmpty ? tint.withValues(alpha: 0.45) : tint,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 3x4 on-screen keypad (1-9, ., 0, backspace) that edits [controller].
class AmountKeypad extends StatelessWidget {
  const AmountKeypad({super.key, required this.controller, this.onChanged, this.maxDigits = 9});

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final int maxDigits;

  void _set(String v) {
    controller.text = v;
    onChanged?.call(v);
  }

  void _press(String key) {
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
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', 'back'];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.15,
      children: [
        for (final k in keys)
          Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colors.borderStrong),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _press(k),
              onLongPress: k == 'back' ? () => _set('') : null,
              child: Center(
                child: k == 'back'
                    ? Icon(Symbols.backspace_rounded, size: 22, color: colors.textPrimary)
                    : Text(k, style: AppTypography.titleLarge.copyWith(fontSize: 20, color: colors.textPrimary)),
              ),
            ),
          ),
      ],
    );
  }
}
