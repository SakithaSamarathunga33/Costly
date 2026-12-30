import 'package:flutter/material.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/inputs/amount_input.dart';
import '../widgets/layout/app_bottom_sheet.dart';
import '../widgets/money/money_text.dart';

/// Edits a budget limit on Add expense's amount pad. Returns the new limit
/// (0 for none), or null when the sheet is closed without Done.
Future<double?> showLimitSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String currencySymbol,
  required double value,
}) =>
    showAppBottomSheet<double>(
      context,
      title: title,
      subtitle: subtitle,
      child: _LimitForm(currencySymbol: currencySymbol, value: value),
    );

class _LimitForm extends StatefulWidget {
  const _LimitForm({required this.currencySymbol, required this.value});

  final String currencySymbol;
  final double value;

  @override
  State<_LimitForm> createState() => _LimitFormState();
}

class _LimitFormState extends State<_LimitForm> {
  late final _amount = TextEditingController(text: _plain(widget.value));
  final _shake = ValueNotifier(0);
  String? _error;

  /// As the pad types it: "" for none, cents only when there are some.
  static String _plain(double v) =>
      v <= 0 ? '' : v.toStringAsFixed(v == v.roundToDouble() ? 0 : 2);

  @override
  void initState() {
    super.initState();
    _amount.addListener(_clearError);
  }

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  /// Shakes the figure and says why; the line is a live region, silent when
  /// its words do not change, so a repeat is read out here.
  void _refuse(String why) {
    _shake.value++;
    if (_error == why) {
      AmountKeypad.announce(context, why);
    } else {
      setState(() => _error = why);
    }
  }

  void _done() => Navigator.pop(context, double.tryParse(_amount.text) ?? 0.0);

  @override
  void dispose() {
    _amount.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AmountInput(
            controller: _amount,
            currencySymbol: widget.currencySymbol,
            type: MoneyType.neutral,
            shake: _shake,
            errorText: _error,
            onSubmit: _done,
          ),
          const SizedBox(height: 16),
          AmountKeypad(controller: _amount, keyHeight: 48, onRejected: _refuse),
          const SizedBox(height: 16),
          AppButton(label: 'Done', onPressed: _done),
        ],
      );
}
