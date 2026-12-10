import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import '../../utils/fx_rates.dart';
import '../feedback/app_button.dart';
import '../layout/app_bottom_sheet.dart';
import 'app_text_field.dart';

/// Asks what one [ForeignCharge.currency] costs in the home currency, saves
/// it for next time and returns it; null when the sheet is closed.
Future<double?> askFxRate(BuildContext context, ForeignCharge charge) async {
  final rate = await showAppBottomSheet<double>(
    context,
    title: 'Exchange rate',
    subtitle: 'Your bank charged ${charge.currency}. Costly keeps '
        '${charge.home}, so it needs your rate.',
    child: _FxRateForm(charge: charge),
  );
  if (rate != null) await FxRates.save(charge.currency, charge.home, rate);
  return rate;
}

class _FxRateForm extends StatefulWidget {
  const _FxRateForm({required this.charge});

  final ForeignCharge charge;

  @override
  State<_FxRateForm> createState() => _FxRateFormState();
}

class _FxRateFormState extends State<_FxRateForm> {
  late final _ctrl = TextEditingController(
      text: widget.charge.rate == null ? '' : _plain(widget.charge.rate!));

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String _money(String code, double v) =>
      '$code ${NumberFormat('#,##0.00').format(v)}';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final c = widget.charge;
    final typed = parseRate(_ctrl.text);
    final converted = typed == null ? null : convertAtRate(c.amount, typed);
    // A rate that converts to nothing, or past the keypad, is refused.
    final rate = converted == null ? null : typed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: '1 ${c.currency} in ${c.home}',
          controller: _ctrl,
          hint: 'e.g. 300',
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) {
            if (rate != null) Navigator.pop(context, rate);
          },
        ),
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            rate == null
                ? 'Charged ${_money(c.currency, c.amount)}'
                : '${_money(c.currency, c.amount)} is about '
                    '${_money(c.home, converted!)}',
            style:
                AppTypography.bodyMedium.copyWith(color: colors.textSecondary),
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AppButton(
          label: 'Use this rate',
          trailingArrow: true,
          onPressed: rate == null ? null : () => Navigator.pop(context, rate),
        ),
      ],
    );
  }
}
