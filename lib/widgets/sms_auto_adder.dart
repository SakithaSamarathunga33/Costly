import 'dart:async';

import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../providers/profile_provider.dart';
import '../providers/sms_inbox_provider.dart';
import '../providers/transaction_provider.dart';
import '../providers/wallet_provider.dart';
import '../services/notification_service.dart';
import '../utils/category_order.dart';
import '../utils/sms_auto_add.dart';

/// Tag on every transaction booked from a bank SMS without a tap, so the user
/// can find them in Activity (search `#sms`) and undo any.
const kSmsAutoTag = 'sms';

/// At most this many bookings a day without a tap; the rest wait for review.
/// With [kAutoAddMaxAmount] it bounds what forged SMS could do.
const int kAutoAddDailyCap = 20;

/// After a failed write, wait this long before trying again, so a full or
/// locked database does not turn into a write-and-toast loop.
const Duration kAutoAddRetryAfter = Duration(minutes: 1);

/// Notification id for the "added from bank SMS" summary (1 is the daily
/// reminder, 3 the monthly report, 1000+ installments).
const int kAutoAddNotificationId = 4;

typedef AutoAddNotifier = Future<void> Function(int count);

Future<void> _notifyBooked(int count) => NotificationService().showInstant(
      id: kAutoAddNotificationId,
      title: 'Added from bank SMS',
      body: count == 1
          ? '1 transaction was added to your wallets. Search #sms in '
              'Activity to review it.'
          : '$count transactions were added to your wallets. Search #sms in '
              'Activity to review them.',
    );

/// Books bank SMS alerts straight into their linked wallet while "Add
/// automatically to linked wallets" is on. Wraps the app under the providers,
/// like `HomeWidgetUpdater`, and runs whenever the inbox, the wallets or the
/// transactions change. What it books is decided by `canAutoAdd` and
/// `walletForAlert`; anything else stays in the inbox for review.
class SmsAutoAdder extends StatefulWidget {
  const SmsAutoAdder({super.key, required this.child, this.notify});

  final Widget child;

  /// Tells the user what was booked; a local notification by default.
  final AutoAddNotifier? notify;

  @override
  State<SmsAutoAdder> createState() => _SmsAutoAdderState();
}

class _SmsAutoAdderState extends State<SmsAutoAdder> {
  static const _dayKey = 'sms_auto_day';
  static const _countKey = 'sms_auto_count';

  late final SmsInboxProvider _inbox = context.read<SmsInboxProvider>();
  late final WalletProvider _wallets = context.read<WalletProvider>();
  late final TransactionProvider _tx = context.read<TransactionProvider>();
  late final ProfileProvider _profile = context.read<ProfileProvider>();

  bool _busy = false;
  bool _again = false;
  DateTime? _retryAfter;

  @override
  void initState() {
    super.initState();
    for (final l in <Listenable>[_inbox, _wallets, _tx]) {
      l.addListener(_run);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  @override
  void dispose() {
    for (final l in <Listenable>[_inbox, _wallets, _tx]) {
      l.removeListener(_run);
    }
    super.dispose();
  }

  /// One pass at a time; a change during a pass triggers one more. Its own
  /// writes notify too, but the next pass then finds nothing left to book.
  Future<void> _run() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      await _bookAll();
    } on Exception catch (e) {
      debugPrint('SMS auto-add: $e');
      _retryAfter = DateTime.now().add(kAutoAddRetryAfter);
    } finally {
      _busy = false;
      if (_again && mounted) {
        _again = false;
        unawaited(_run());
      }
    }
  }

  bool get _ready =>
      _inbox.autoAdd &&
      _inbox.loaded &&
      _profile.isSetUp &&
      _tx.hasLoaded &&
      // During a fetch the list is the old (or, after a restore, empty) one,
      // and "already entered by hand" would compare against the wrong rows.
      !_tx.isLoading &&
      _wallets.wallets.isNotEmpty &&
      (_retryAfter == null || DateTime.now().isAfter(_retryAfter!));

  Future<void> _bookAll() async {
    if (!_ready) return;
    final prefs = await SharedPreferences.getInstance();
    final today = DateUtils.dateOnly(DateTime.now()).toIso8601String();
    var bookedToday =
        prefs.getString(_dayKey) == today ? prefs.getInt(_countKey) ?? 0 : 0;
    var booked = 0;
    final ids = [for (final i in _inbox.pending) i.id];
    for (final id in ids) {
      if (!mounted || !_ready || bookedToday >= kAutoAddDailyCap) break;
      // Re-read each item just before booking: the user may have ignored it
      // while this pass waited, and rows booked a moment ago must count.
      final item = _inbox.pending.where((i) => i.id == id).firstOrNull;
      if (item == null ||
          !canAutoAdd(item,
              since: _inbox.autoAddSince,
              homeCurrency: _profile.userCurrency,
              booked: _tx.allTransactions)) {
        continue;
      }
      final wallet = walletForAlert(item, _wallets.wallets);
      if (wallet == null) continue;
      final category =
          categoryForTitle(_tx.allTransactions, item.type, item.title) ??
              'Other';
      final add = item.type == 'income' ? _tx.addIncome : _tx.addExpense;
      final ok = await add(
        userId: _profile.userId,
        title: item.title,
        amount: item.amount,
        category: category,
        date: item.date,
        tags: const [kSmsAutoTag],
        walletId: wallet.id,
      );
      if (!ok) {
        // Stop here and leave the item pending; retry later, not now.
        _retryAfter = DateTime.now().add(kAutoAddRetryAfter);
        break;
      }
      booked++;
      bookedToday++;
      await prefs.setString(_dayKey, today);
      await prefs.setInt(_countKey, bookedToday);
      // If this write fails, the row is booked and the item still pending:
      // "already entered" (same day, same amount) keeps it from booking again.
      await _inbox.markAdded(item.id);
    }
    if (booked > 0) {
      try {
        await (widget.notify ?? _notifyBooked)(booked);
      } on Exception catch (e) {
        debugPrint('SMS auto-add notification: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
