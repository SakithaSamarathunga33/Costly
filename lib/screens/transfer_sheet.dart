import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/transaction_model.dart';
import '../models/wallet_model.dart';
import '../providers/profile_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/money_input.dart' show toCents;
import '../utils/top_toast.dart';
import '../utils/wallet_balance.dart';
import '../widgets/app_animations.dart';
import '../widgets/feedback/app_button.dart';
import '../widgets/feedback/tappable.dart';
import '../widgets/inputs/amount_input.dart';
import '../widgets/inputs/app_text_field.dart';
import '../widgets/inputs/date_field.dart';
import '../widgets/inputs/wallet_picker.dart';
import '../widgets/layout/app_card.dart';
import '../widgets/layout/app_top_bar.dart';
import '../widgets/layout/sheet_screen.dart';
import '../widgets/money/bank_logo.dart';
import '../widgets/money/category_icon.dart';
import '../widgets/money/money_text.dart';
import '../widgets/money/wallets_card.dart' show walletMoney;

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

  final _amountFocus = FocusNode();
  final _scroll = ScrollController();

  /// Shakes the figure each time it changes.
  final _shake = ValueNotifier(0);

  /// Shown under the figure: a refused key, no amount, a failed save.
  String? _error;

  /// Half turns of the swap button, one per swap.
  int _swaps = 0;

  /// The last change was a swap, so the wallets cross over rather than fade.
  bool _crossing = false;

  /// Home's eye: while its amounts are hidden, so are the balances here. Null
  /// until the setting is read.
  bool? _hideBalances;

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
    // Any change to the amount answers what was wrong.
    _amount.addListener(() => setState(() => _error = null));
    SharedPreferences.getInstance().then((prefs) {
      if (!mounted) return;
      setState(() => _hideBalances = prefs.getBool('hide_balance') ?? false);
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    _amountFocus.dispose();
    _scroll.dispose();
    _shake.dispose();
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
    setState(() {
      from ? _from = picked : _to = picked;
      _crossing = false;
      _error = null;
    });
  }

  void _swap() {
    HapticFeedback.selectionClick();
    final from = _from;
    setState(() {
      _from = _to;
      _to = from;
      _swaps++;
      _crossing = true;
      _error = null;
    });
  }

  /// Why these two wallets cannot be used, or null. Shown as soon as it is
  /// true rather than on Move money.
  String? _walletError(WalletProvider wallets) {
    if (wallets.wallets.isEmpty || _from != _to) return null;
    return wallets.hasMany
        ? 'Pick two different wallets'
        : 'Add a second wallet to move money';
  }

  /// Shakes the figure and shows [why] under it. The line is a live region,
  /// which says nothing when its words do not change, so a repeat is read out.
  void _refuse(String why, {required String? shown}) {
    _shake.value++;
    if (shown == why) {
      AmountKeypad.announce(context, why);
    } else {
      setState(() => _error = why);
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    final walletError = _walletError(context.read<WalletProvider>());
    final shown = _error ?? walletError;
    final amount = double.tryParse(_amount.text.trim());
    if (amount == null || amount <= 0) {
      unawaited(HapticFeedback.heavyImpact());
      _refuse('Enter an amount above 0', shown: shown);
      _amountFocus.requestFocus();
      return;
    }
    if (_from == null || _to == null || _from == _to) {
      unawaited(HapticFeedback.heavyImpact());
      _refuse(walletError ?? 'Pick two different wallets', shown: shown);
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
      _refuse(tx.error ?? 'Could not save the transfer', shown: _error);
    }
  }

  /// What each wallet holds without this transfer, or null while the rows
  /// are not loaded (a made-up balance is worse than none).
  Map<String, double>? _balances(
      WalletProvider wallets, TransactionProvider tx) {
    if (_hideBalances == null || !tx.hasLoaded) return null;
    final editing = widget.initial?.id;
    return walletBalances(
        wallets.wallets, tx.allTransactions.where((t) => t.id != editing));
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  /// From over To in one card, with the swap button on the line between them.
  Widget _wallets(WalletProvider wallets, String symbol) {
    final colors = context.colors;
    final balances = _balances(wallets, context.watch<TransactionProvider>());
    final amount = double.tryParse(_amount.text.trim()) ?? 0;

    Widget side({required bool from}) {
      final id = from ? _from : _to;
      final before = balances?[id];
      return _WalletSide(
        side: from ? 'From' : 'To',
        wallet: wallets.byId(id),
        symbol: symbol,
        before: before,
        // Nothing moves until there is an amount and somewhere to move it.
        after: before == null || amount <= 0 || _from == _to
            ? null
            : toCents(before + (from ? -amount : amount)),
        hidden: _hideBalances ?? true,
        // The wallet arriving on a swap comes from the other row.
        enterFrom: !_crossing ? 0 : (from ? 1 : -1),
        onTap: () => _pick(from, wallets),
      );
    }

    return AppCard(
      padding: EdgeInsets.zero,
      color: colors.isDark ? colors.surfaceVariant : null,
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              side(from: true),
              Divider(height: 1, thickness: 1, color: colors.border),
              side(from: false),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: AnimatedRotation(
              turns: _swaps / 2,
              duration: AppMotion.of(context, AppMotion.normal),
              curve: AppMotion.standard,
              child: PressScale(
                child: CircleIconButton(
                  icon: Symbols.swap_vert_rounded,
                  label: 'Swap wallets',
                  onTap: _swap,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateAndNote() {
    final date = DetailPill(
      icon: Symbols.calendar_today_rounded,
      label: DateUtils.isSameDay(_date, DateTime.now())
          ? 'Today'
          : DateFormat('d MMM').format(_date),
      active: true,
      onTap: _pickDate,
    );
    final note = AppTextField(
      label: 'Note',
      controller: _notes,
      hint: 'e.g. ATM withdrawal',
    );
    // Side by side while both fit; large text gets a line each.
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [date, const SizedBox(height: 10), note],
      );
    }
    return Row(children: [
      date,
      const SizedBox(width: 10),
      Expanded(child: note),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final wallets = context.watch<WalletProvider>();
    final symbol = context.watch<ProfileProvider>().currencySymbol;
    _defaults(wallets);
    final shown = _error ?? _walletError(wallets);
    // Writing the note: the phone's keyboard takes the keypad's place.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;

    return SheetScreen(
      title: widget.initial == null ? 'Transfer' : 'Edit transfer',
      subtitle: 'Move money between your wallets.',
      child: LayoutBuilder(
        builder: (context, box) => Column(
          children: [
            Expanded(
              child: Scrollbar(
                controller: _scroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AmountInput(
                        controller: _amount,
                        currencySymbol: symbol,
                        type: MoneyType.transfer,
                        focusNode: _amountFocus,
                        errorText: shown,
                        shake: _shake,
                        onSubmit: _submit,
                      ),
                      const SizedBox(height: 10),
                      _wallets(wallets, symbol),
                      const SizedBox(height: 12),
                      _dateAndNote(),
                    ],
                  ),
                ),
              ),
            ),
            if (!typing) ...[
              const SizedBox(height: 10),
              AmountKeypad(
                controller: _amount,
                keyHeight: 48,
                // As on the add sheet: the gaps close on short screens, the
                // keys keep their size.
                rowGap: box.maxHeight >= 700 ? 8 : 4,
                onRejected: (why) => _refuse(why, shown: shown),
              ),
            ],
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 16),
              child: AppButton(
                label: widget.initial == null ? 'Move money' : 'Save changes',
                loading: _saving,
                trailingArrow: true,
                onPressed: _saving ? null : _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One side of the transfer: From or To, the wallet, and what it holds before
/// and after. A tap picks another wallet.
class _WalletSide extends StatelessWidget {
  const _WalletSide({
    required this.side,
    required this.wallet,
    required this.symbol,
    required this.before,
    required this.after,
    required this.hidden,
    required this.enterFrom,
    required this.onTap,
  });

  /// 'From' or 'To'.
  final String side;
  final WalletModel? wallet;
  final String symbol;

  /// Null while the balances are not known.
  final double? before;

  /// Null until an amount is typed.
  final double? after;
  final bool hidden;

  /// Where a new wallet slides in from: 1 below, -1 above, 0 only fades.
  final double enterFrom;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final name = wallet?.name ?? 'Wallet';
    final now = before == null
        ? null
        : hidden
            ? '$symbol ••••'
            : walletMoney(symbol, toCents(before!));
    final then = after == null || hidden ? null : walletMoney(symbol, after!);
    final spoken = [
      '$side wallet: $name',
      if (now != null) hidden ? 'balance hidden' : now,
      if (then != null) '$then after this',
    ].join(', ');

    return PressScale(
      child: Tappable(
        label: spoken,
        radius: AppRadius.lg,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          // Room on the right for the swap button.
          padding: const EdgeInsets.fromLTRB(14, 10, 64, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(side,
                  style: AppTypography.bodySmall
                      .copyWith(color: colors.textSecondary)),
              const SizedBox(height: 4),
              AnimatedSwitcher(
                duration: AppMotion.of(context, AppMotion.normal),
                switchInCurve: AppMotion.standard,
                switchOutCurve: AppMotion.standard,
                transitionBuilder: (child, t) => FadeTransition(
                  opacity: t,
                  child: SlideTransition(
                    position: Tween(
                            begin: Offset(0, enterFrom * 0.5), end: Offset.zero)
                        .animate(t),
                    child: child,
                  ),
                ),
                child: Row(
                  key: ValueKey(wallet?.id),
                  children: [
                    if (wallet?.bank case final bank?)
                      BankLogo(bank: bank, size: 34)
                    else
                      CategoryIcon(
                        icon: getCategoryIcon(wallet?.icon ?? ''),
                        color: Color(wallet?.color ?? 0xFF9B6BD6),
                        size: 34,
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Flexible(
                              child: Text(name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelLarge
                                      .copyWith(color: colors.textPrimary)),
                            ),
                            const SizedBox(width: 2),
                            Icon(Symbols.expand_more_rounded,
                                size: 18, color: colors.textSecondary),
                          ]),
                          if (now != null) _balance(context, now, then),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "Rs 2,000 → Rs 1,800"; the second part takes its own line when the two
  /// do not fit on one.
  Widget _balance(BuildContext context, String now, String? then) {
    final colors = context.colors;
    final style = AppTypography.bodyMedium.copyWith(
        color: colors.textSecondary, fontFeatures: AppTypography.tabular);
    return Wrap(
      spacing: 4,
      children: [
        Text(now, style: style),
        if (then != null)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Symbols.arrow_forward_rounded,
                size: 14, color: colors.textSecondary),
            const SizedBox(width: 4),
            Flexible(
              child: Text(then,
                  style: style.copyWith(
                      color: colors.textPrimary, fontWeight: FontWeight.w600)),
            ),
          ]),
      ],
    );
  }
}
