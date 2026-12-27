import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/custom_bank.dart';
import '../../providers/bank_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/wallet_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../utils/attempt_write.dart';
import '../../utils/sms_parser.dart' show kSmsBanks;
import '../feedback/app_button.dart';
import '../feedback/confirm_dialog.dart';
import '../layout/app_bottom_sheet.dart';
import '../money/bank_logo.dart';
import 'app_text_field.dart';
import 'own_picture.dart';

/// Adds a bank of the user's own, or edits [bank]. Returns the bank's id, or
/// null when nothing was saved (or it was deleted).
Future<String?> showBankEditorSheet(BuildContext context, {CustomBank? bank}) =>
    showAppBottomSheet<String>(
      context,
      title: bank == null ? 'Add your bank' : 'Edit bank',
      child: _BankForm(bank: bank),
    );

class _BankForm extends StatefulWidget {
  const _BankForm({this.bank});

  final CustomBank? bank;

  @override
  State<_BankForm> createState() => _BankFormState();
}

class _BankFormState extends State<_BankForm> {
  late final _name = TextEditingController(text: widget.bank?.name ?? '');
  late String? _logo = widget.bank?.logo;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? _error(BankProvider banks) {
    final name = _name.text.trim().toLowerCase();
    if (name.length > kMaxBankName) return 'Use at most $kMaxBankName letters';
    final taken = banks.banks.any(
            (b) => b.id != widget.bank?.id && b.name.toLowerCase() == name) ||
        kSmsBanks.values.any((b) => b.toLowerCase() == name);
    return taken ? 'This bank is already in the list' : null;
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final banks = context.read<BankProvider>();
    String? id;
    final ok = await attemptWrite(context, () async {
      final saved =
          await banks.save(id: widget.bank?.id, name: _name.text, logo: _logo);
      id = saved.id;
    }, failure: "Couldn't save the bank");
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, id);
  }

  Future<void> _delete(CustomBank bank) async {
    final banks = context.read<BankProvider>();
    final wallets = context.read<WalletProvider>();
    final userId = context.read<ProfileProvider>().userId;
    final yes = await showConfirmDialog(
      context,
      title: 'Delete "${bank.name}"?',
      message: 'Wallets that use it stay, with their own icon instead.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!yes || !mounted) return;
    final ok = await attemptWrite(context, () => banks.delete(bank.id),
        failure: "Couldn't delete ${bank.name}");
    // The unlinked wallets changed underneath the provider.
    if (ok) await wallets.fetch(userId);
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final banks = context.watch<BankProvider>();
    final name = _name.text.trim();
    final error = _error(banks);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            BankMark(name: name.isEmpty ? '?' : name, logo: _logo, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PillButton(
                    label: _logo == null ? 'Add its logo' : 'Change logo',
                    tone: colors.lavender,
                    onPressed: () async {
                      final picked = await pickOwnPicture(context);
                      if (picked != null && mounted) {
                        setState(() => _logo = picked);
                      }
                    },
                  ),
                  if (_logo != null)
                    PillButton(
                      label: 'Remove',
                      onPressed: () => setState(() => _logo = null),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Bank name',
          controller: _name,
          hint: 'e.g. Chase',
          errorText: error,
          autofocus: widget.bank == null,
        ),
        const SizedBox(height: 10),
        Text(
          'For your wallets. Its SMS are not read, so add its transactions '
          'yourself.',
          style: AppTypography.bodySmall.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 18),
        AppButton(
          label: widget.bank == null ? 'Add bank' : 'Save bank',
          loading: _busy,
          onPressed: _busy || name.isEmpty || error != null ? null : _save,
        ),
        if (widget.bank case final bank?) ...[
          const SizedBox(height: 8),
          AppButton(
            label: 'Delete bank',
            variant: AppButtonVariant.text,
            onPressed: _busy ? null : () => _delete(bank),
          ),
        ],
      ],
    );
  }
}
