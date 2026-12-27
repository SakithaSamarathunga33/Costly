import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sms_item.dart';
import '../services/sms_inbox_service.dart';
import '../utils/friendly_error.dart';
import '../utils/sms_parser.dart';

/// One message from the phone's SMS inbox, as the native reader returns it.
class RawSms {
  const RawSms(this.sender, this.body, this.date);
  final String sender;
  final String body;
  final DateTime date;
}

typedef SmsReader = Future<List<RawSms>> Function(DateTime since);

/// Only the GitHub APK asks for READ_SMS; the Play build has no such
/// permission (see the `github` / `play` flavours in build.gradle.kts).
bool get smsReadingSupported =>
    defaultTargetPlatform == TargetPlatform.android && appFlavor == 'github';

const _channel = MethodChannel('costly/sms');

/// The native side drops every sender not in [kSmsSenderPrefixes], so other
/// messages (people, OTPs from apps, promotions) never reach Dart.
Future<List<RawSms>> _readFromPhone(DateTime since) async {
  final rows =
      await _channel.invokeListMethod<Map<Object?, Object?>>('readSince', {
            'since': since.millisecondsSinceEpoch,
            'prefixes': kSmsSenderPrefixes,
          }) ??
          const [];
  return [
    for (final r in rows)
      if (r['date'] case final num date)
        RawSms('${r['sender']}', '${r['body']}',
            DateTime.fromMillisecondsSinceEpoch(date.toInt())),
  ];
}

Future<bool> _askPermission() async =>
    await _channel.invokeMethod<bool>('requestPermission') ?? false;

/// Where the bank SMS inbox works: every bank it reads is Sri Lankan.
const String kSmsCountry = 'LK';

/// The opt-in "From SMS" inbox: reads bank alerts when the app opens, keeps
/// what they parse to, and lets the user add or ignore each one. Nothing is
/// added without a tap unless the user turns on [autoAdd], and then only what
/// `canAutoAdd` allows into a linked wallet (see `SmsAutoAdder`).
class SmsInboxProvider extends ChangeNotifier {
  SmsInboxProvider({
    bool? supported,
    bool allowed = true,
    SmsReader? reader,
    Future<bool> Function()? requestPermission,
    SmsInboxService? service,
  })  : _supported = supported ?? smsReadingSupported,
        _allowed = allowed,
        _read = reader ?? _readFromPhone,
        _requestPermission = requestPermission ?? _askPermission,
        _service = service ?? SmsInboxService();

  static const _enabledKey = 'sms_enabled';
  static const _scannedKey = 'sms_scanned_until';
  static const _autoSinceKey = 'sms_auto_since';
  static const firstLookBack = Duration(days: 30);

  /// This build may read SMS at all (the GitHub flavour).
  final bool _supported;

  /// The user is in Sri Lanka, whose banks these are; see [setRegion].
  bool _allowed;

  /// False hides the whole feature and stops every scan.
  bool get supported => _supported && _allowed;
  final SmsReader _read;
  final Future<bool> Function() _requestPermission;
  final SmsInboxService _service;

  bool _enabled = false;
  bool get enabled => supported && _enabled;

  /// When "Add automatically to linked wallets" was turned on; null while
  /// off. Only alerts dated after it are added without a tap, so turning it
  /// on never books the backlog (see `SmsAutoAdder`).
  DateTime? _autoAddSince;
  DateTime? get autoAddSince => _autoAddSince;
  bool get autoAdd => _autoAddSince != null;

  /// True while Android's permission prompt is open; the switch waits.
  bool _requesting = false;
  bool get requesting => _requesting;

  List<SmsItem> _items = const [];
  List<SmsItem> get pending => !supported
      ? const []
      : _items.where((i) => i.status == SmsStatus.pending).toList();

  String? _error;
  String? get error => _error;

  bool _scanning = false;

  /// False from [clear] until [load] has read the store again. The auto-adder
  /// waits for it: during an erase or restore the providers reload one by one,
  /// and booking then would compare alerts with an empty transaction list.
  bool _loaded = false;
  bool get loaded => _loaded;

  /// Bumped by [clear] and [disable], so a scan that started before them does
  /// not write its results afterwards.
  int _generation = 0;
  AppLifecycleListener? _lifecycle;

  /// The inbox reads Sri Lankan banks, so it exists only for people there
  /// ([country] is the profile's). Leaving the country switches reading and
  /// auto-add off, so coming back never books what piled up.
  Future<void> setRegion(String? country) async {
    final allowed = country == kSmsCountry;
    if (!_supported || allowed == _allowed) return;
    _allowed = allowed;
    await (allowed ? start() : disable());
  }

  /// Loads the inbox and scans now and each time the app comes back to the
  /// front, so new alerts show up without a background service.
  Future<void> start() async {
    if (!supported) return;
    _lifecycle ??= AppLifecycleListener(onResume: scan);
    try {
      await load();
    } on Exception catch (e) {
      _fail(e);
      return;
    }
    await scan();
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (!supported) return;
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool(_enabledKey) ?? false;
    final since = prefs.getInt(_autoSinceKey);
    _autoAddSince =
        since == null ? null : DateTime.fromMillisecondsSinceEpoch(since);
    await _reload();
    _loaded = true;
    notifyListeners();
  }

  /// Asks for the SMS permission and, when granted, turns reading on and
  /// scans. False when the user refuses or the build cannot read SMS.
  Future<bool> enable() async {
    if (!supported || _requesting) return false;
    _requesting = true;
    notifyListeners();
    try {
      if (!await _requestPermission()) return false;
    } finally {
      _requesting = false;
      notifyListeners();
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, true);
    _enabled = true;
    _error = null;
    notifyListeners();
    await scan();
    return true;
  }

  /// Also turns auto-add off: reading again later must not book the alerts
  /// that piled up meanwhile.
  Future<void> disable() async {
    _generation++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, false);
    await prefs.remove(_autoSinceKey);
    _enabled = false;
    _autoAddSince = null;
    notifyListeners();
  }

  /// Reads bank SMS that arrived since the last scan (30 days back the
  /// first time) and files new ones as pending.
  Future<void> scan() async {
    if (!enabled || _scanning) return;
    _scanning = true;
    final generation = _generation;
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final last = prefs.getInt(_scannedKey);
      final since = last != null
          ? DateTime.fromMillisecondsSinceEpoch(last)
          : now.subtract(firstLookBack);
      final messages = await _read(since);
      if (generation != _generation || !enabled) return;
      final found = <SmsItem>[];
      var newest = since;
      for (final m in messages) {
        // A future-dated SMS (a phone clock change) must not push the mark
        // ahead and hide the alerts that arrive before that time.
        if (m.date.isAfter(newest) && !m.date.isAfter(now)) newest = m.date;
        final t = parseBankSms(m.sender, m.body, m.date);
        if (t != null) {
          found.add(SmsItem.fromParsed(m.sender, m.body, m.date, t));
        }
      }
      await _service.addNew(found);
      await prefs.setInt(_scannedKey, newest.millisecondsSinceEpoch);
      _error = null;
      await _reload();
    } on PlatformException catch (e) {
      // Permission revoked in Settings: switch off rather than fail on
      // every resume; the user can turn it back on.
      if (e.code == 'denied') {
        await disable();
        _error = 'SMS access was turned off in Android settings';
        notifyListeners();
      } else {
        _fail(e);
      }
    } on Exception catch (e) {
      _fail(e);
    } finally {
      _scanning = false;
    }
  }

  void _fail(Exception e) {
    _error = friendlyError(e, "Couldn't read your bank SMS");
    notifyListeners();
  }

  /// Turns auto-add on only once notifications are allowed: every automatic
  /// booking is announced, so without them nothing would be. Asked here, when
  /// the user acts, never during a scan. False when they were refused.
  Future<bool> turnOnAutoAdd(
      {required Future<bool> Function() askNotifications}) async {
    if (!await askNotifications()) return false;
    await setAutoAdd(true);
    return true;
  }

  Future<void> setAutoAdd(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    if (on) {
      // Whole milliseconds, as stored, so a restart reads the same moment.
      final now = DateTime.fromMillisecondsSinceEpoch(
          DateTime.now().millisecondsSinceEpoch);
      await prefs.setInt(_autoSinceKey, now.millisecondsSinceEpoch);
      _autoAddSince = now;
    } else {
      await prefs.remove(_autoSinceKey);
      _autoAddSince = null;
    }
    notifyListeners();
  }

  /// Ignores every pending item, for someone who already entered them by
  /// hand. Returns their ids so the toast's Undo can bring them back.
  Future<List<String>> ignoreAll() async {
    final ids = [for (final i in pending) i.id];
    await _service.setStatusMany(ids, SmsStatus.ignored);
    await _reload();
    return ids;
  }

  Future<void> restoreAll(List<String> ids) async {
    await _restampAutoAdd();
    await _service.setStatusMany(ids, SmsStatus.pending);
    await _reload();
  }

  Future<void> markAdded(String id) => _setStatus(id, SmsStatus.added);
  Future<void> ignore(String id) => _setStatus(id, SmsStatus.ignored);

  Future<void> restore(String id) async {
    await _restampAutoAdd();
    await _setStatus(id, SmsStatus.pending);
  }

  /// Moves the auto-add mark to now (when on), so alerts the user brought
  /// back with Undo, or ones that predate a newly linked wallet, are left for
  /// a tap instead of booked at once.
  Future<void> restampAutoAdd() => _restampAutoAdd();

  Future<void> _restampAutoAdd() async {
    if (autoAdd) await setAutoAdd(true);
  }

  Future<void> _setStatus(String id, SmsStatus status) async {
    await _service.setStatus(id, status);
    await _reload();
  }

  static String _walletKey(SmsItem i) =>
      'sms_wallet_${i.bank}_${i.card ? 'card' : ''}${i.account ?? ''}';

  /// The wallet last used for this item's bank account, if any.
  Future<String?> walletFor(SmsItem item) async =>
      (await SharedPreferences.getInstance()).getString(_walletKey(item));

  Future<void> rememberWallet(SmsItem item, String? walletId) async {
    final prefs = await SharedPreferences.getInstance();
    if (walletId == null) {
      await prefs.remove(_walletKey(item));
    } else {
      await prefs.setString(_walletKey(item), walletId);
    }
  }

  Future<void> _reload() async {
    final all = await _service.getAll();
    all.sort((a, b) => b.date.compareTo(a.date));
    _items = all;
    notifyListeners();
  }

  /// After an erase or restore the store has been replaced; forget it.
  /// Also turns auto-add off and pauses it until [load]: an erased or
  /// restored phone starts with it off. Everything in memory is reset before
  /// the first await, so callers that do not wait are still safe; waiting
  /// also guarantees the stored mark is gone.
  Future<void> clear() async {
    _generation++;
    _items = const [];
    _error = null;
    _loaded = false;
    _autoAddSince = null;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).remove(_autoSinceKey);
    } on Exception catch (e) {
      // In-memory auto-add is already off; only a restart could bring it back.
      debugPrint('SMS inbox: could not clear the auto-add mark: $e');
    }
  }
}
