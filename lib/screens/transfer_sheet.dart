import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../models/transaction_model.dart';
import '../providers/profile_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_colors.dart';
import '../utils/top_toast.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/inputs/amount_input.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/date_field.dart';
import '../widgets/inputs/wallet_picker.dart';
import '../widgets/layout/sheet_screen.dart';
import '../widgets/money/money_text.dart';

/// Move money between two wallets. Saves one row of type 'transfer', which no
/// income or expense total ever counts. Editing an existing transfer opens
/// the same sheet with [initial].
class TransferSheet extends StatefulWidget {
  const TransferSheet({super.key, this.initial});

  final TransactionModel? initial;

  @override
  State<TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends State<TransferSheet> {
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  late DateTime _date;
  String? _from;
  String? _to;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _amount = TextEditingController(
        text: initial == null
            ? ''
            : (initial.amount == initial.amount.roundToDouble()
                ? initial.amount.toStringAsFixed(0)
                : initial.amount.toStringAsFixed(2)));
    _notes = TextEditingController(text: initial?.notes ?? '');
    _date = initial?.date ?? DateTime.now();
    _from = initial?.walletId;
    _to = initial?.toWalletId;
    _amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Resolves the pickers against the wallets: from defaults to the default
  /// wallet, to defaults to the first other one.
  void _defaults(WalletProvider wallets) {
    if (wallets.wallets.isEmpty) return;
    _from ??= wallets.defaultWallet.id;
    _to ??= wallets.wallets
        .firstWhere((w) => w.id != _from, orElse: () => wallets.defaultWallet)
        .id;
  }

  Future<void> _pick(bool from, WalletProvider wallets) async {
    final current = from ? _from : _to;
    final picked = await showWalletPicker(
      context,
      title: from ? 'From wallet' : 'To wallet',
      wallets: [
        for (final w in wallets.wallets)
          WalletOption(
              id: w.id,
              name: w.name,
              iconKey: w.icon,
              colorValue: w.color,
              bank: w.bank),
      ],
      selectedId: current,
    );
    if (picked == null || !mounted) return;
    setState(() => from ? _from = picked : _to = picked);
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) {
      showTopToast(context, 'Enter an amount to move', isError: true);
      return;
    }
    if (_from == null || _to == null || _from == _to) {
      showTopToast(context, 'Pick two different wallets', isError: true);
      return;
    }
    final auth = context.read<ProfileProvider>();
    final tx = context.read<TransactionProvider>();
    setState(() => _saving = true);
    final initial = widget.initial;
    final ok = initial == null
        ? await tx.addTransfer(
            userId: auth.userId,
            fromWalletId: _from!,
            toWalletId: _to!,
            amount: amount,
            date: _date,
            notes: _notes.text.trim(),
          )
        : await tx.updateTransaction(initial.copyWith(
            amount: amount,
            date: _date,
            notes: _notes.text.trim(),
            walletId: _from,
            toWalletId: _to,
          ));
    if (!mounted) return;
    if (ok) {
      showTopToast(
          context, initial == null ? 'Money moved' : 'Transfer updated');
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    } else {
      setState(() => _saving = false);
      showTopToast(context, tx.error ?? 'Could not save the transfer',
          isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final wallets = context.watch<WalletProvider>();
    final auth = context.watch<ProfileProvider>();
    _defaults(wallets);
    String name(String? id) => wallets.byId(id)?.name ?? 'Wallet';
    final now = DateTime.now();
    final dateLabel = DateUtils.isSameDay(_date, now)
        ? 'Today'
        : DateFormat('d MMM').format(_date);

    return SheetScreen(
      title: widget.initial == null ? 'Transfer' : 'Edit transfer',
      subtitle: 'Move money between your wallets.',
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 10, bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AmountInput(
                    controller: _amount,
                    currencySymbol: auth.currencySymbol,
                    type: MoneyType.transfer,
                    boxed: true,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: DetailPill(
                          icon: Symbols.account_balance_wallet_rounded,
                          label: name(_from),
                          active: true,
                          onTap: () => _pick(true, wallets),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(Symbols.arrow_forward_rounded,
                            size: 18, color: colors.textSecondary),
                      ),
                      Expanded(
                        child: DetailPill(
                          icon: Symbols.account_balance_wallet_rounded,
                          label: name(_to),
                          active: true,
                          onTap: () => _pick(false, wallets),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      DetailPill(
                        icon: Symbols.calendar_today_rounded,
                        label: dateLabel,
                        active: true,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _date,
                            firstDate: DateTime(2020),
                            lastDate: now,
                          );
                          if (picked != null) setState(() => _date = picked);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    label: 'Note',
                    controller: _notes,
                    hint: 'e.g. ATM withdrawal',
                  ),
                  const SizedBox(height: 10),
                  AmountKeypad(controller: _amount),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 16),
            child: AppButton(
              label: widget.initial == null ? 'Move money' : 'Save changes',
              loading: _saving,
              muted: _amount.text.isEmpty,
              trailingArrow: true,
              onPressed: _saving ? null : _submit,
            ),
          ),
        ],
      ),
    );
  }
}
