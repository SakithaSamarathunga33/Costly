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

  /// The balances last shown, kept while saving: the saved row must not be
  /// counted again under the closing sheet.
  Map<String, double>? _shownBalances;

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
    _walletsChanged();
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
    _walletsChanged();
  }

  /// Reads the new direction out, or brings the figure's error into view.
  void _walletsChanged() {
    final wallets = context.read<WalletProvider>();
    if (_walletError(wallets) != null) return _showFigure();
    AmountKeypad.announce(
        context,
        'From ${wallets.byId(_from)?.name ?? 'Wallet'}, '
        'to ${wallets.byId(_to)?.name ?? 'Wallet'}');
  }

  /// Errors sit under the figure, which a small phone may have scrolled away.
  void _showFigure() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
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
    _showFigure();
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
      // Back during the save has already closed the sheet.
      if (ModalRoute.of(context)?.isCurrent ?? false) {
        await Navigator.of(context).maybePop();
      }
    } else {
      setState(() => _saving = false);
      _refuse(tx.error ?? 'Could not save the transfer', shown: _error);
    }
  }

  /// What each wallet holds without this transfer, or null while the rows
  /// are not loaded (a made-up balance is worse than none).
  Map<String, double>? _balances(
      WalletProvider wallets, TransactionProvider tx) {
    if (_saving) return _shownBalances;
    if (_hideBalances == null || !tx.hasLoaded) return _shownBalances = null;
    final editing = widget.initial?.id;
    return _shownBalances = walletBalances(
        wallets.wallets, tx.allTransactions.where((t) => t.id != editing));
  }

  Future<void> _pickDate() async {
    // A restored transfer can be dated outside the usual range.
    final now = DateTime.now();
    final floor = DateTime(2020);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _date.isBefore(floor) ? _date : floor,
      lastDate: _date.isAfter(now) ? _date : now,
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  /// From over To in one card, with the swap button on the line between them.
  Widget _wallets(WalletProvider wallets, String symbol) {
    final colors = context.colors;
    final balances = _balances(wallets, context.watch<TransactionProvider>());
    final amount = double.tryParse(_amount.text.trim()) ?? 0;

    // Nothing moves until there is an amount and somewhere to move it.
    double? after(double? before, double change) =>
        before == null || amount <= 0 || _from == _to
            ? null
            : toCents(before + change);

    final fromBefore = balances?[_from];
    final fromAfter = after(fromBefore, -amount);
    // Allowed, only pointed out; silent while balances are hidden, since it
    // would give the balance away.
    final below = _hideBalances == false && fromAfter != null && fromAfter < 0;

    Widget side({required bool from}) {
      final id = from ? _from : _to;
      final before = balances?[id];
      return _WalletSide(
        side: from ? 'From' : 'To',
        wallet: wallets.byId(id),
        symbol: symbol,
        before: before,
        after: from ? fromAfter : after(before, amount),
        warn: from && below,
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
              if (below)
                _BelowZero('${wallets.byId(_from)?.name ?? 'Wallet'} will '
                    '${toCents(fromBefore!) < 0 ? 'stay' : 'go'} below zero'),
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
    final day = DateUtils.isSameDay(_date, DateTime.now())
        ? 'Today'
        : DateFormat('d MMM').format(_date);
    final date = DetailPill(
      icon: Symbols.calendar_today_rounded,
      label: day,
      semanticLabel: 'Date: $day',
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
      child: LayoutBuilder(builder: (context, box) {
        // The gaps close on short screens, the keys keep their size.
        final roomy = box.maxHeight >= 700;
        final keypad = Padding(
          padding: const EdgeInsets.only(top: 10),
          child: AmountKeypad(
            controller: _amount,
            keyHeight: 48,
            rowGap: roomy ? 8 : 4,
            onRejected: (why) => _refuse(why, shown: shown),
          ),
        );
        // Landscape or split screen: no height to pin it, so it scrolls.
        final pinned = box.maxHeight >= _kPinKeypadFrom;
        return Column(
          children: [
            Expanded(
              child: Scrollbar(
                controller: _scroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.symmetric(vertical: roomy ? 12 : 4),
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
                      if (!typing && !pinned) keypad,
                    ],
                  ),
                ),
              ),
            ),
            if (!typing && pinned) keypad,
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
        );
      }),
    );
  }
}

/// Sheet height from which the keypad stays pinned under the wallets.
const double _kPinKeypadFrom = 400;

/// The line under From when the move leaves it below zero: icon and words, so
/// it is never colour alone, and a live region, so it is read as it appears.
class _BelowZero extends StatelessWidget {
  const _BelowZero(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Padding(
      // Lines up with the wallet's name; clear of the swap button.
      padding: const EdgeInsets.fromLTRB(58, 0, 64, 4),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Row(children: [
          Icon(Symbols.warning_rounded, size: 16, color: colors.warning),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: AppTypography.bodySmall.copyWith(color: colors.warning)),
          ),
        ]),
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
    required this.warn,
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

  /// Shows [after] in the warning colour; [_BelowZero] says why.
  final bool warn;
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
    String say(String money) => money.replaceFirst('− ', 'minus ');
    final spoken = [
      '$side wallet: $name',
      if (now != null) hidden ? 'balance hidden' : 'balance ${say(now)}',
      if (then != null) '${say(then)} after this',
    ].join(', ');

    final sideLabel = Text(side,
        style: AppTypography.bodySmall.copyWith(color: colors.textSecondary));
    final title = _crossing(
      context,
      Row(children: [
        Flexible(
          child: Text(name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style:
                  AppTypography.labelLarge.copyWith(color: colors.textPrimary)),
        ),
        const SizedBox(width: 2),
        Icon(Symbols.expand_more_rounded,
            size: 18, color: colors.textSecondary),
      ]),
    );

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
          padding: const EdgeInsets.fromLTRB(14, 8, 64, 8),
          child: Row(children: [
            _crossing(
              context,
              wallet?.bank == null
                  ? CategoryIcon(
                      icon: getCategoryIcon(wallet?.icon ?? ''),
                      color: Color(wallet?.color ?? 0xFF9B6BD6),
                      size: 34,
                    )
                  : BankLogo(bank: wallet!.bank!, size: 34),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The label stays put while the wallets cross; large text
                  // gives it a line of its own.
                  if (MediaQuery.textScalerOf(context).scale(1) > 1.3) ...[
                    sideLabel,
                    title,
                  ] else
                    Row(children: [
                      sideLabel,
                      const SizedBox(width: 6),
                      Expanded(child: title),
                    ]),
                  if (now != null)
                    _crossing(context, _balance(context, now, then)),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// Fades [child] over when the wallet changes, sliding from the other side
  /// on a swap.
  Widget _crossing(BuildContext context, Widget child) => AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.normal),
        switchInCurve: AppMotion.standard,
        // Flipped: it runs backwards, and the old text must be gone before the
        // new one is readable.
        switchOutCurve: AppMotion.standard.flipped,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.centerLeft,
          children: [...previous, if (current != null) current],
        ),
        transitionBuilder: (child, t) => FadeTransition(
          opacity: t,
          child: SlideTransition(
            position: Tween(begin: Offset(0, enterFrom * 0.5), end: Offset.zero)
                .animate(t),
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey(wallet?.id), child: child),
      );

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
                      color: warn ? colors.warning : colors.textPrimary,
                      fontWeight: FontWeight.w600)),
            ),
          ]),
      ],
    );
  }
}
